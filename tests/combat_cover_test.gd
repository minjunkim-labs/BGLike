extends SceneTree
## 은/엄폐(#358) 회귀 검사: cover.md 4-2 테스트 케이스, 갱신, 곡사 예외, 적 원거리 AI 5기준, UI 미리보기, 9개 스테이지 배치.

var failures: int = 0
var checks: int = 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	# 기름병 던지기의 사거리는 민첩 면 수의 절반이다. 엄폐를 사이에 둘 만큼 먼 사거리로 본다.
	preload("res://tests/monster_baseline.gd").use_grown_dice()
	preload("res://tests/monster_baseline.gd").learn_all_skills()
	_test_cover_20_cases()
	_test_round_bodies()
	_test_thin_walls()
	_test_prop_target_and_dynamic_updates()
	await _test_direct_vs_indirect_actions()
	_test_aimed_cell_height()
	await _test_blast_reaches_behind_cover()
	_test_wind_bow_only_lifts_basic_attack()
	await _test_whistle_skips_covered()
	await _test_enemy_archer_ai()
	await _test_ui_preview_and_selection_block()
	await _test_all_nine_stages_opening_cover()
	_test_scenery_stands_in_the_fight()
	print("Combat cover: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error("FAIL: " + message)


func _make_unit(kind: CombatUnit.Kind, is_ally: bool, cell: Vector2i) -> CombatUnit:
	var unit: CombatUnit = CombatUnit.new()
	unit.kind = kind
	unit.is_ally = is_ally
	unit.cell = cell
	unit.hit_points = unit.get_max_hit_points()
	return unit


func _test_cover_20_cases() -> void:
	# 1. 장애물 없음
	var g: CombatGrid = CombatGrid.new()
	var r: CombatCover.Result = CombatCover.evaluate(g, Vector2i(0, 0), 2, Vector2i(4, 0), 2, true)
	_check(not r.blocked and r.blocking_cells.is_empty(), "케이스 1: 장애물 없음 -> 통과")

	# 2. 바위가 중간
	g = CombatGrid.new()
	g.props.append(CombatGrid.Prop.new(Vector2i(2, 0), "rock"))
	r = CombatCover.evaluate(g, Vector2i(0, 0), 2, Vector2i(4, 0), 2, true)
	_check(r.blocked and r.blocking_cells == [Vector2i(2, 0)] and r.reason == "바위에 가려짐", "케이스 2: 바위가 중간 -> 막힘 (2,0)")

	# 3. 박스가 중간(대상 키 2)
	g = CombatGrid.new()
	g.props.append(CombatGrid.Prop.new(Vector2i(2, 0), "crate"))
	r = CombatCover.evaluate(g, Vector2i(0, 0), 2, Vector2i(4, 0), 2, true)
	_check(not r.blocked, "케이스 3: 박스가 중간(대상 키 2) -> 통과")

	# 4. 박스가 대상 바로 앞, 대상 새끼거미 -> 막힘; 박스 파괴 시 통과
	g = CombatGrid.new()
	var crate: CombatGrid.Prop = CombatGrid.Prop.new(Vector2i(3, 0), "crate")
	g.props.append(crate)
	r = CombatCover.evaluate(g, Vector2i(0, 0), 2, Vector2i(4, 0), 1, true)
	_check(r.blocked and r.blocking_cells == [Vector2i(3, 0)], "케이스 4: 박스가 새끼거미 바로 앞 -> 막힘 (3,0)")
	g.props.erase(crate)
	r = CombatCover.evaluate(g, Vector2i(0, 0), 2, Vector2i(4, 0), 1, true)
	_check(not r.blocked, "케이스 4(갱신): 박스 파괴 뒤 -> 통과")

	# 5. 박스가 공격자 바로 앞, 대상 새끼거미 -> 통과
	g = CombatGrid.new()
	g.props.append(CombatGrid.Prop.new(Vector2i(1, 0), "crate"))
	r = CombatCover.evaluate(g, Vector2i(0, 0), 2, Vector2i(4, 0), 1, true)
	_check(not r.blocked, "케이스 5: 박스가 공격자 바로 앞(대상 새끼거미) -> 통과")

	# 6. 공격자 바닥 2, 박스가 중간 -> 통과
	g = CombatGrid.new()
	g.heights[Vector2i(0, 0)] = 2
	g.props.append(CombatGrid.Prop.new(Vector2i(2, 0), "crate"))
	r = CombatCover.evaluate(g, Vector2i(0, 0), 2, Vector2i(4, 0), 2, true)
	_check(not r.blocked, "케이스 6: 공격자 바닥 2, 박스 중간 -> 통과")

	# 7. 공격자 바닥 2, 바위가 대상 바로 앞 -> 막힘 (3,0)
	g = CombatGrid.new()
	g.heights[Vector2i(0, 0)] = 2
	g.props.append(CombatGrid.Prop.new(Vector2i(3, 0), "rock"))
	r = CombatCover.evaluate(g, Vector2i(0, 0), 2, Vector2i(4, 0), 2, true)
	_check(r.blocked and r.blocking_cells == [Vector2i(3, 0)], "케이스 7: 공격자 바닥 2, 바위 대상 바로 앞 -> 막힘 (3,0)")

	# 8. 대상 바닥 2, 바위가 중간(낮은 곳) -> 통과
	g = CombatGrid.new()
	g.heights[Vector2i(4, 0)] = 2
	g.props.append(CombatGrid.Prop.new(Vector2i(2, 0), "rock"))
	r = CombatCover.evaluate(g, Vector2i(0, 0), 2, Vector2i(4, 0), 2, true)
	_check(not r.blocked, "케이스 8: 대상 바닥 2, 바위 중간 -> 통과")

	# 9. 중간 칸 바닥 2(언덕) -> 막힘 (2,0)
	g = CombatGrid.new()
	g.heights[Vector2i(2, 0)] = 2
	r = CombatCover.evaluate(g, Vector2i(0, 0), 2, Vector2i(4, 0), 2, true)
	_check(r.blocked and r.blocking_cells == [Vector2i(2, 0)] and r.reason == "지형에 가려짐", "케이스 9: 중간 칸 바닥 2 -> 막힘 (2,0)")

	# 10. 중간 칸 바닥 1 -> 통과
	g = CombatGrid.new()
	g.heights[Vector2i(2, 0)] = 1
	r = CombatCover.evaluate(g, Vector2i(0, 0), 2, Vector2i(4, 0), 2, true)
	_check(not r.blocked, "케이스 10: 중간 칸 바닥 1 -> 통과")

	# 11. 모서리 통과: 닿는 칸 (2,0)만 바위 -> 통과
	g = CombatGrid.new()
	g.props.append(CombatGrid.Prop.new(Vector2i(2, 0), "rock"))
	r = CombatCover.evaluate(g, Vector2i(0, 0), 2, Vector2i(3, 1), 2, true)
	_check(not r.blocked, "케이스 11: 모서리 닿는 칸 (2,0)만 바위 -> 통과")

	# 12. 모서리 통과: 닿는 칸 (2,0)과 (1,1) 모두 바위 -> 막힘 (1,1), (2,0)
	g = CombatGrid.new()
	g.props.append(CombatGrid.Prop.new(Vector2i(2, 0), "rock"))
	g.props.append(CombatGrid.Prop.new(Vector2i(1, 1), "rock"))
	r = CombatCover.evaluate(g, Vector2i(0, 0), 2, Vector2i(3, 1), 2, true)
	_check(r.blocked and r.blocking_cells == [Vector2i(1, 1), Vector2i(2, 0)], "케이스 12: 모서리 두 칸 모두 바위 -> 막힘 (1,1),(2,0)")

	# 13. 정대각선, 지나는 칸 (1,1)이 바위 -> 막힘 (1,1)
	g = CombatGrid.new()
	g.props.append(CombatGrid.Prop.new(Vector2i(1, 1), "rock"))
	r = CombatCover.evaluate(g, Vector2i(0, 0), 2, Vector2i(3, 3), 2, true)
	_check(r.blocked and r.blocking_cells == [Vector2i(1, 1)], "케이스 13: 정대각선 지나는 칸 (1,1) 바위 -> 막힘 (1,1)")

	# 14. 정대각선, 닿는 칸 (1,0)과 (0,1)이 바위 -> 막힘 (0,1), (1,0)
	g = CombatGrid.new()
	g.props.append(CombatGrid.Prop.new(Vector2i(1, 0), "rock"))
	g.props.append(CombatGrid.Prop.new(Vector2i(0, 1), "rock"))
	r = CombatCover.evaluate(g, Vector2i(0, 0), 2, Vector2i(2, 2), 2, true)
	_check(r.blocked and r.blocking_cells == [Vector2i(0, 1), Vector2i(1, 0)], "케이스 14: 정대각선 닿는 두 칸 바위 -> 막힘 (0,1),(1,0)")

	# 15. 적 유닛(키 2)이 중간 -> 막힘 (2,0)
	g = CombatGrid.new()
	var mid_enemy: CombatUnit = _make_unit(CombatUnit.Kind.WARRIOR, false, Vector2i(2, 0))
	g.units = [mid_enemy]
	r = CombatCover.evaluate(g, Vector2i(0, 0), 2, Vector2i(4, 0), 2, true)
	_check(r.blocked and r.blocking_cells == [Vector2i(2, 0)] and r.reason == "적에게 가려짐", "케이스 15: 적 키 2 중간 -> 막힘 (2,0)")
	mid_enemy.free()

	# 16. 아군 유닛(키 2)이 중간 -> 통과
	g = CombatGrid.new()
	var mid_ally: CombatUnit = _make_unit(CombatUnit.Kind.WARRIOR, true, Vector2i(2, 0))
	g.units = [mid_ally]
	r = CombatCover.evaluate(g, Vector2i(0, 0), 2, Vector2i(4, 0), 2, true)
	_check(not r.blocked, "케이스 16: 아군 키 2 중간 -> 통과")
	mid_ally.free()

	# 17. 적 새끼거미(키 1)가 중간 -> 통과
	g = CombatGrid.new()
	var mid_spider: CombatUnit = _make_unit(CombatUnit.Kind.SPIDERLING, false, Vector2i(2, 0))
	g.units = [mid_spider]
	r = CombatCover.evaluate(g, Vector2i(0, 0), 2, Vector2i(4, 0), 2, true)
	_check(not r.blocked, "케이스 17: 적 새끼거미 중간(대상 키 2) -> 통과")
	mid_spider.free()

	# 18. 낭떠러지(바닥 없음)가 중간 -> 통과
	g = CombatGrid.new()
	g.pits = [Vector2i(2, 0)]
	r = CombatCover.evaluate(g, Vector2i(0, 0), 2, Vector2i(4, 0), 2, true)
	_check(not r.blocked, "케이스 18: 낭떠러지 중간 -> 통과")

	# 19. 물 칸(바닥 0)이 중간 -> 통과
	g = CombatGrid.new()
	g.water_cells = [Vector2i(2, 0)]
	r = CombatCover.evaluate(g, Vector2i(0, 0), 2, Vector2i(4, 0), 2, true)
	_check(not r.blocked, "케이스 19: 물 칸 중간 -> 통과")

	# 20. 나무(높이 3)가 중간, 공격자 바닥 3 -> 막힘 (2,0)
	g = CombatGrid.new()
	g.heights[Vector2i(0, 0)] = 3
	g.blocked_cells = [Vector2i(2, 0)]
	g.trees = [Vector2i(2, 0)]
	r = CombatCover.evaluate(g, Vector2i(0, 0), 2, Vector2i(4, 0), 2, true)
	_check(r.blocked and r.blocking_cells == [Vector2i(2, 0)] and r.reason == "나무에 가려짐", "케이스 20: 나무 중간·공격자 바닥 3 -> 막힘 (2,0)")


## 가운데에 서 있는 것은 몸만 가린다(바위·상자·적은 반지름 0.4칸, 나무는 0.3칸). 칸을 채우는 집·바위벽·높은 바닥은 그대로다(cover.md 2-3).
func _test_round_bodies() -> void:
	var from: Vector2i = Vector2i(0, 0)
	# 21. 한 칸 옆으로 비낀 선(가운데에서 0.447칸) -> 통과. 같은 자리에 칸을 채우는 집이 있으면 막힌다.
	var g: CombatGrid = _tree_grid([Vector2i(1, 1)])
	_check(not CombatCover.evaluate(g, from, 2, Vector2i(2, 1), 2, true).blocked, "케이스 21: 나무를 비낀 선 -> 통과")
	g = _scenery_grid([Vector2i(1, 1)], "cottage")
	var r: CombatCover.Result = CombatCover.evaluate(g, from, 2, Vector2i(2, 1), 2, true)
	_check(r.blocked and r.blocking_cells == [Vector2i(1, 1)], "케이스 22: 같은 자리의 집 -> 막힘 (1,1)")

	# 23. 양옆 두 바위는 그림이 맞닿아 막히고, 두 나무는 줄기 사이가 비어 통과한다.
	g = CombatGrid.new()
	for cell: Vector2i in [Vector2i(1, 0), Vector2i(1, 1)]:
		g.props.append(CombatGrid.Prop.new(cell, "rock"))
	r = CombatCover.evaluate(g, from, 2, Vector2i(2, 1), 2, true)
	_check(r.blocked and r.blocking_cells == [Vector2i(1, 0), Vector2i(1, 1)] and r.reason == "바위에 가려짐",
		"케이스 23: 두 바위 사이 -> 막힘 (1,0), (1,1)")
	_check(not CombatCover.evaluate(_tree_grid([Vector2i(1, 0), Vector2i(1, 1)]), from, 2, Vector2i(2, 1), 2, true).blocked,
		"케이스 33: 두 나무 줄기 사이 -> 통과")
	_check(not CombatCover.evaluate(_tree_grid([Vector2i(1, 0), Vector2i(0, 1)]), from, 2, Vector2i(2, 2), 2, true).blocked,
		"케이스 34: 정대각선으로 두 나무 사이 -> 통과")

	# 24. 모서리만 스치는 긴 선(0.6칸) -> 통과. 15번 피드백의 배치.
	g = _tree_grid([Vector2i(1, 0)])
	_check(not CombatCover.evaluate(g, from, 2, Vector2i(4, -3), 2, true).blocked, "케이스 24: 나무 모서리를 스치는 선 -> 통과")

	# 25. 가운데에서 0.243칸 -> 줄기에 막힘
	g = _tree_grid([Vector2i(1, 0)])
	r = CombatCover.evaluate(g, from, 2, Vector2i(4, 1), 2, true)
	_check(r.blocked and r.blocking_cells == [Vector2i(1, 0)], "케이스 25: 나무 줄기에 닿는 선 -> 막힘 (1,0)")
	_check(r.hit_t > 0.125 and r.hit_t < 0.25, "막히는 지점은 칸 가장자리가 아니라 줄기에 닿는 곳이다: %f" % r.hit_t)

	# 나무가 선 바닥이 높아 땅에 먼저 막히면 막히는 지점도 땅이다. 칸에 들며 막히는 선과 칸 안에서 땅으로 내려가는 선.
	g = _tree_grid([Vector2i(1, 0)])
	g.heights[Vector2i(1, 0)] = 3
	r = CombatCover.evaluate(g, from, 2, Vector2i(2, 0), 2, true)
	_check(r.blocked and is_equal_approx(r.hit_t, 0.25), "높은 바닥의 나무: 칸 가장자리의 땅에 막힘 %f" % r.hit_t)
	g.heights = {from: 1, Vector2i(1, 0): 2}
	r = CombatCover.evaluate(g, from, 2, Vector2i(2, 0), 2, true)
	_check(r.blocked and is_equal_approx(r.hit_t, 1.0 / 3.0), "높은 바닥의 나무: 줄기 앞의 땅에 막힘 %f" % r.hit_t)

	# 26. 비껴가도 나무가 선 바닥이 높으면 지형이 막는다.
	g = _tree_grid([Vector2i(1, 1)])
	g.heights[Vector2i(1, 1)] = 2
	r = CombatCover.evaluate(g, from, 2, Vector2i(2, 1), 2, true)
	_check(r.blocked and r.reason == "지형에 가려짐", "케이스 26: 높은 바닥의 나무를 비낀 선 -> 지형에 막힘")

	# 35. 가운데에서 0.316칸은 줄기(0.3)를 비끼지만 바위(0.4)에는 닿는다.
	_check(not CombatCover.evaluate(_tree_grid([Vector2i(1, 0)]), from, 2, Vector2i(3, 1), 2, true).blocked,
		"케이스 35: 줄기 바로 옆을 지나는 선 -> 통과")
	g = CombatGrid.new()
	g.props.append(CombatGrid.Prop.new(Vector2i(1, 0), "rock"))
	_check(CombatCover.evaluate(g, from, 2, Vector2i(3, 1), 2, true).blocked, "케이스 36: 같은 선 앞의 바위 -> 막힘")


## 무너진 벽은 벽 그림에 겹쳐 보이는 땅만 가린다. 벽 앞과 오른쪽 끝 바깥을 지나는 선은 통과하고, 벽을 건너거나 왼쪽 끝 바로 뒤를 지나는 선은 막힌다.
func _test_thin_walls() -> void:
	var wall: CombatGrid = _scenery_grid([Vector2i(2, 2)], "ruin_wall")
	var r: CombatCover.Result = CombatCover.evaluate(wall, Vector2i(2, 4), 2, Vector2i(2, 0), 2, true)
	_check(r.blocked and r.blocking_cells == [Vector2i(2, 2)] and r.reason == "벽에 가려짐" and is_equal_approx(r.hit_t, 0.475),
		"케이스 37: 앞에서 벽을 건너는 선 -> 앞면에서 막힘: %f" % r.hit_t)
	r = CombatCover.evaluate(wall, Vector2i(2, 0), 2, Vector2i(2, 4), 2, true)
	_check(r.blocked and is_equal_approx(r.hit_t, 0.375), "케이스 38: 뒤에서 건너는 선 -> 칸에 들며 막힘: %f" % r.hit_t)
	_check(CombatCover.evaluate(wall, Vector2i(0, 2), 2, Vector2i(4, 2), 2, true).blocked, "케이스 39: 벽을 따라 쏘는 선 -> 막힘")
	# (0,2)에서 (4,1)로 가는 선은 (2,2)의 왼쪽 반에서 세로 -0.375..-0.5를 지난다. (0,3)에서 (4,2)는 앞쪽 0.375..0.5다.
	_check(CombatCover.evaluate(wall, Vector2i(0, 2), 2, Vector2i(4, 1), 2, true).blocked, "케이스 40: 벽 왼쪽 끝 바로 뒤를 지나는 선 -> 막힘")
	_check(not CombatCover.evaluate(wall, Vector2i(0, 3), 2, Vector2i(4, 2), 2, true).blocked, "케이스 41: 벽 앞 빈 땅을 지나는 선 -> 통과")
	# (0,4)에서 (3,1)로 가는 정대각선은 (2,2)의 가운데를 지나고, (1,3)에서 (3,2)는 앞면에서 0.15칸 떨어져 지난다.
	_check(CombatCover.evaluate(wall, Vector2i(0, 4), 2, Vector2i(4, 0), 2, true).blocked, "케이스 42: 벽 가운데를 비스듬히 건너는 선 -> 막힘")
	_check(not CombatCover.evaluate(wall, Vector2i(1, 3), 2, Vector2i(3, 2), 2, true).blocked, "케이스 43: 벽 앞면을 스치듯 지나는 선 -> 통과")
	# (1,1)에서 (5,3)으로 가는 선은 벽 오른쪽 끝 바깥의 모서리만 지난다. 화면에서 벽 그림에 겹치지 않는다.
	_check(not CombatCover.evaluate(wall, Vector2i(1, 1), 2, Vector2i(5, 3), 2, true).blocked, "케이스 45: 벽 오른쪽 끝 바깥을 지나는 선 -> 통과")
	# 정대각선이 두 벽의 모서리 점을 지난다. 한 벽의 앞쪽 모서리와 다른 벽의 오른쪽 모서리라 비어 있다.
	_check(not CombatCover.evaluate(_scenery_grid([Vector2i(1, 0), Vector2i(0, 1)], "ruin_wall"), Vector2i(0, 0), 2, Vector2i(2, 2), 2, true).blocked,
		"케이스 44: 두 벽의 모서리 사이 -> 통과")
	# 벽은 칸의 (-x, -y) 모서리만 막는다. 그 모서리가 집과 맞닿으면 사이로 지나갈 수 없다.
	for wall_first: bool in [true, false]:
		var corner: CombatGrid = _scenery_grid([Vector2i(3, 3), Vector2i(2, 2)], "ruin_wall")
		corner.scenery_kinds[Vector2i(2, 2) if wall_first else Vector2i(3, 3)] = "cottage"
		for ends: Array in [[Vector2i(2, 3), Vector2i(3, 2)], [Vector2i(3, 2), Vector2i(2, 3)]]:
			_check(CombatCover.evaluate(corner, ends[0], 2, ends[1], 2, true).blocked == wall_first,
				"케이스 %d: 벽 모서리와 집 사이 %s" % [46 if wall_first else 47, ends])


func _scenery_grid(cells: Array[Vector2i], kind: String) -> CombatGrid:
	var g: CombatGrid = CombatGrid.new()
	g.blocked_cells = cells.duplicate()
	for cell: Vector2i in cells:
		g.scenery_kinds[cell] = kind
	return g


func _tree_grid(cells: Array[Vector2i]) -> CombatGrid:
	var g: CombatGrid = CombatGrid.new()
	g.blocked_cells = cells.duplicate()
	g.trees = cells.duplicate()
	return g


func _test_prop_target_and_dynamic_updates() -> void:
	var g: CombatGrid = CombatGrid.new()
	var archer: CombatUnit = _make_unit(CombatUnit.Kind.ARCHER, true, Vector2i(0, 0))
	var target_crate: CombatGrid.Prop = CombatGrid.Prop.new(Vector2i(4, 0), "crate")
	var front_crate: CombatGrid.Prop = CombatGrid.Prop.new(Vector2i(3, 0), "crate")
	var near_crate: CombatGrid.Prop = CombatGrid.Prop.new(Vector2i(1, 0), "crate")
	g.props = [target_crate, front_crate]
	_check(CombatCover.check_prop(g, archer, target_crate).blocked,
		"박스 대상 끝 높이 0.5: 대상 바로 앞 박스에 가려짐")
	g.props = [target_crate, near_crate]
	_check(not CombatCover.check_prop(g, archer, target_crate).blocked,
		"박스 대상 끝 높이 0.5: 공격자 바로 앞 박스는 넘어 쏨")
	# 막고 있던 적이 이동하거나 쓰러지면 즉시 통과
	var blocker: CombatUnit = _make_unit(CombatUnit.Kind.WARRIOR, false, Vector2i(2, 0))
	var rear_enemy: CombatUnit = _make_unit(CombatUnit.Kind.WARRIOR, false, Vector2i(4, 0))
	g.props.clear()
	g.units = [archer, blocker, rear_enemy]
	_check(CombatCover.check_unit(g, archer, rear_enemy).blocked, "중간 적에 가려짐")
	blocker.cell = Vector2i(2, 1)
	_check(not CombatCover.check_unit(g, archer, rear_enemy).blocked, "막던 적이 이동하면 즉시 통과")
	blocker.cell = Vector2i(2, 0)
	blocker.hit_points = 0
	_check(not CombatCover.check_unit(g, archer, rear_enemy).blocked, "막던 적이 전투 불능이면 즉시 통과")
	archer.free()
	blocker.free()
	rear_enemy.free()


## (0, 0)의 궁수와 (4, 0)의 적, 그 사이 (2, 0)의 바위.
func _rock_fixture(kind: CombatUnit.Kind = CombatUnit.Kind.ARCHER) -> Dictionary:
	var g: CombatGrid = CombatGrid.new()
	var turns: CombatTurns = CombatTurns.new()
	var actions: CombatActions = CombatActions.new()
	actions.grid = g
	actions.dice = CombatDice.new()
	actions.dice.seed = 358
	var units: Array[CombatUnit] = [_make_unit(kind, true, Vector2i(0, 0)), _make_unit(CombatUnit.Kind.WARRIOR, false, Vector2i(4, 0))]
	turns.start(units, actions.dice)
	actions.initialize(units, turns)
	turns.current_unit = units[0]
	g.props.append(CombatGrid.Prop.new(Vector2i(2, 0), "rock"))
	return {"grid": g, "actions": actions, "units": units}


func _test_direct_vs_indirect_actions() -> void:
	var f: Dictionary = _rock_fixture()
	var actions: CombatActions = f["actions"]
	var archer: CombatUnit = f["units"][0]
	var enemy: CombatUnit = f["units"][1]
	_check(not actions.can_target(archer, enemy, "attack"), "바위 뒤 적은 궁수 기본 공격(직사) 대상 불가")
	archer.potions.assign(["oil_bottle", "poison_fog_bottle", "water_bottle"])
	for action: String in ["trick_arrow", "firework_arrow", "oil_throw", "oil_bottle", "poison_fog_bottle", "water_bottle"]:
		# 병은 바위 바로 뒤의 빈 칸을, 두 화살은 빈 칸과 적의 칸을 겨눈다.
		for cell: Vector2i in ([Vector2i(3, 0)] if action not in CombatActionRules.FIRE_ACTIONS else [Vector2i(3, 0), enemy.cell]) as Array[Vector2i]:
			var cover: CombatCover.Result = actions.cover_for_cell(archer, cell, action)
			_check(not actions.can_aim(archer, action, cell) and cell not in actions.aim_cells(archer, action)
				and cell in actions.open_aim_cells(archer, action)
				and cover.reason == "바위에 가려짐" and cover.blocking_cells == [Vector2i(2, 0)],
				"%s: 바위 뒤 %s은 겨눌 수 없음" % [action, cell])
		_check(actions.can_aim(archer, action, Vector2i(2, 0)) and actions.can_aim(archer, action, Vector2i(3, 2)),
			"%s: 바위 칸과 옆으로 비킨 칸은 겨눔" % action)
	_check(not await actions.trick_arrow(archer, enemy.cell) and not await actions.firework_arrow(archer, enemy.cell)
		and not actions.throw_oil(archer, Vector2i(3, 0)) and not actions.throw_bottle(archer, Vector2i(3, 0), "oil_bottle")
		and archer.action_left == 1 and archer.bonus_action_left == 1 and archer.potions.size() == 3
		and archer.firework_arrow_left == 1 and archer.oil_throw_left == 1, "가려진 칸에 쓰면 거부하고 아무것도 쓰지 않음")
	_check(actions.can_aim(archer, "firework_arrow", archer.cell), "폭죽 화살은 자기 발밑을 겨눔")
	_check(actions.can_aim(archer, "fog", enemy.cell) and not actions.cover_for_cell(archer, enemy.cell, "keystone").blocked,
		"독안개와 쐐기돌은 엄폐를 보지 않음")
	(f["grid"] as CombatGrid).props.clear()
	_check(actions.can_aim(archer, "trick_arrow", enemy.cell) and actions.can_aim(archer, "oil_throw", Vector2i(3, 0)),
		"바위가 없어지면 바로 겨눌 수 있음")
	var ally_warrior: CombatUnit = _make_unit(CombatUnit.Kind.WARRIOR, true, Vector2i(0, 1))
	var novice_archer: CombatUnit = _make_unit(CombatUnit.Kind.ARCHER, false, Vector2i(7, 0))
	_check(CombatCover.is_direct_fire(archer, "attack") and CombatCover.is_direct_fire(novice_archer, "attack")
		and CombatCover.is_direct_fire(archer, "whistle") and CombatCover.is_direct_fire(ally_warrior, "oil_bottle")
		and not CombatCover.is_direct_fire(archer, "bow_bash")
		and not CombatCover.is_direct_fire(novice_archer, "disengage")
		and not CombatCover.is_direct_fire(novice_archer, "fog")
		and not CombatCover.is_direct_fire(ally_warrior, "attack")
		and not CombatCover.is_direct_fire(enemy, "attack")
		and not CombatCover.is_direct_fire(null, "trick_arrow"),
		"엄폐에 막히는 것은 궁수의 원거리 동작과 기름병, 풋내기 궁수의 기본 공격")
	ally_warrior.free()
	novice_archer.free()
	_free_fixture(f)
	# 기름병 아이템은 전사와 마법사가 던져도 막힌다.
	for kind: CombatUnit.Kind in [CombatUnit.Kind.WARRIOR, CombatUnit.Kind.MAGE] as Array[CombatUnit.Kind]:
		var thrower: Dictionary = _rock_fixture(kind)
		var props: Array[CombatGrid.Prop] = (thrower["grid"] as CombatGrid).props
		props[0].cell = Vector2i(1, 0)
		_check(not (thrower["actions"] as CombatActions).can_aim(thrower["units"][0], "oil_bottle", Vector2i(2, 0)),
			"기름병은 직업 %d이 던져도 바위에 막힘" % kind)
		props.clear()
		_check((thrower["actions"] as CombatActions).can_aim(thrower["units"][0], "oil_bottle", Vector2i(2, 0)),
			"기름병은 직업 %d이 던져도 바위가 없으면 닿음" % kind)
		_free_fixture(thrower)


## 칸을 겨눌 때의 끝 높이(cover.md 2-4): 유닛과 물체는 그 높이의 절반, 빈 칸은 키 2인 유닛과 같다.
func _test_aimed_cell_height() -> void:
	var f: Dictionary = _rock_fixture()
	var actions: CombatActions = f["actions"]
	var g: CombatGrid = f["grid"]
	var archer: CombatUnit = f["units"][0]
	var enemy: CombatUnit = f["units"][1]
	var front: CombatGrid.Prop = CombatGrid.Prop.new(Vector2i(3, 0), "crate")
	g.props = [front]
	enemy.cell = Vector2i(4, 5)
	_check(actions.can_aim(archer, "trick_arrow", Vector2i(4, 0)), "케이스 27: 상자 바로 뒤의 빈 칸 -> 통과")
	enemy.cell = Vector2i(4, 0)
	_check(actions.can_aim(archer, "trick_arrow", enemy.cell), "케이스 28: 상자 바로 뒤의 키 2 유닛 -> 통과")
	enemy.kind = CombatUnit.Kind.SPIDERLING
	_check(not actions.can_aim(archer, "trick_arrow", enemy.cell), "케이스 29: 상자 바로 뒤의 새끼 거미 -> 막힘")
	enemy.cell = Vector2i(4, 5)
	g.props.append(CombatGrid.Prop.new(Vector2i(4, 0), "crate"))
	_check(not actions.can_aim(archer, "trick_arrow", Vector2i(4, 0)), "케이스 30: 상자 바로 뒤의 상자 -> 막힘")
	var selection: CombatSelection = CombatSelection.new()
	selection.choose_action(archer, actions, "trick_arrow")
	_check(selection.build_preview(archer, actions, f["units"]).blocked_props == [g.prop_at(Vector2i(4, 0))], "가려진 상자만 회색이 됨")
	g.props = [front]
	front.kind = "rock"
	g.blocked_cells = [Vector2i(4, 0)]
	g.trees = [Vector2i(4, 0)]
	g.heights[Vector2i(4, 0)] = 1
	_check(actions.can_aim(archer, "trick_arrow", Vector2i(4, 0)), "케이스 31: 바닥 1의 나무(끝 높이 2.5)는 앞의 바위 너머로 겨눔")
	g.blocked_cells = []
	g.trees = []
	_check(not actions.can_aim(archer, "trick_arrow", Vector2i(4, 0)), "케이스 32: 나무가 타서 빈 칸(끝 높이 2)이 되면 앞의 바위에 막힘")
	_free_fixture(f)


## 폭발과 기름은 목표 칸이 보이면 그 주변의 가려진 칸에도 닿는다.
func _test_blast_reaches_behind_cover() -> void:
	var f: Dictionary = _rock_fixture()
	var actions: CombatActions = f["actions"]
	var archer: CombatUnit = f["units"][0]
	var enemy: CombatUnit = f["units"][1]
	enemy.cell = Vector2i(3, 0)
	enemy.hit_points = 100
	var center: Vector2i = Vector2i(3, 1)
	_check(not actions.can_aim(archer, "firework_arrow", enemy.cell) and actions.can_aim(archer, "firework_arrow", center)
		and enemy.cell in actions.aim_area(archer, "firework_arrow", center), "폭죽 화살: 보이는 옆 칸을 겨누면 가려진 적도 범위 안")
	_check(actions.throw_oil(archer, center) and actions.grounds.oil_at(enemy.cell) != null, "기름병: 가려진 칸에도 기름이 깔림")
	await actions.firework_arrow(archer, center)
	_check(enemy.hit_points < 100 and enemy.get_status_count("burn") == 2, "폭죽 화살: 가려진 적도 폭발과 점화에 맞음")
	_free_fixture(f)


## 바람 활은 기본 공격만 엄폐를 넘긴다.
func _test_wind_bow_only_lifts_basic_attack() -> void:
	var f: Dictionary = _rock_fixture()
	var actions: CombatActions = f["actions"]
	var archer: CombatUnit = f["units"][0]
	var enemy: CombatUnit = f["units"][1]
	enemy.cell = Vector2i(3, 0)
	archer.weapon = CombatLoot.new().make_item("wind_bow", {"attack_bonus": 1, "damage_bonus": 1})
	_check(actions.can_target(archer, enemy, "attack"), "바람 활의 기본 공격은 바위를 넘김")
	for action: String in ["trick_arrow", "firework_arrow", "oil_throw"]:
		_check(not actions.can_aim(archer, action, enemy.cell), "바람 활을 껴도 %s은 바위에 막힘" % action)
	_check(actions.whistle_targets(archer, enemy.cell).is_empty(), "바람 활을 껴도 효시는 바위 뒤 적에게 닿지 않음")
	_check(CombatCover.is_direct_fire(archer, "arrow_barrage"), "바람 활은 애기살 퍼붓기를 바꾸지 않음")
	_free_fixture(f)


## 효시는 아무 방향으로나 쏘고, 띠 안이라도 가려진 적은 내성굴림을 하지 않고 산만함도 받지 않는다.
func _test_whistle_skips_covered() -> void:
	var f: Dictionary = _rock_fixture()
	var actions: CombatActions = f["actions"]
	var units: Array[CombatUnit] = f["units"]
	var archer: CombatUnit = units[0]
	var covered: CombatUnit = units[1]
	var open: CombatUnit = _make_unit(CombatUnit.Kind.WARRIOR, false, Vector2i(3, 1))
	units.append(open)
	var east: Vector2i = Vector2i(9, 0)
	_check(actions.whistle_band_enemies(archer, east) == [covered, open] and actions.whistle_targets(archer, east) == [open],
		"띠 안의 두 적 가운데 바위 뒤의 적은 대상이 아님")
	var selection: CombatSelection = CombatSelection.new()
	selection.choose_action(archer, actions, "whistle")
	covered.cell = Vector2i(3, 0)
	open.cell = Vector2i(0, 5)
	_check(selection.build_preview(archer, actions, units).previewed_units == [open], "마우스가 맵 밖이면 더 가까워도 가려진 적 대신 맞을 적 쪽을 보임")
	covered.cell = Vector2i(4, 0)
	open.cell = Vector2i(3, 1)
	selection.choose_facing(archer, actions, east)
	var preview: CombatSelection.Preview = selection.build_preview(archer, actions, units)
	_check(preview.previewed_units == [open] and preview.blocked_units == [covered]
		and preview.target_note.count("%") == 1, "쏘기 전 미리보기에서 가려진 적이 빠지고 회색이 됨: " + preview.target_note)
	var hover: CombatSelection.CoverHover = selection.evaluate_cover_hover(archer, actions, units, covered, null)
	_check(hover.active and hover.result.reason == "바위에 가려짐" and not selection.evaluate_cover_hover(archer, actions, units, open, null).active,
		"띠 안의 가려진 적에만 막힌 이유를 알림")
	var sides: int = open.get_ability_sides(CombatUnit.Ability.WILL)
	actions.dice = preload("res://tests/scripted_dice.gd").new([1], [sides])
	_check(await actions.whistle(archer, east) and open.distracted_turns == 2 and covered.distracted_turns == 0,
		"내성굴림은 보이는 적만 한 번, 가려진 적은 산만함을 받지 않음")
	_free_fixture(f)


func _setup_ai_fixture(archer_cell: Vector2i, ally_cells: Array[Vector2i], rocks: Array[Vector2i],
		walls: Array[Vector2i] = []) -> Dictionary:
	var g: CombatGrid = CombatGrid.new()
	g.map_size = Vector2i(10, 10)
	g.blocked_cells = walls.duplicate()
	var turns: CombatTurns = CombatTurns.new()
	var actions: CombatActions = CombatActions.new()
	actions.grid = g
	actions.dice = CombatDice.new()
	actions.dice.seed = 358
	var units: Array[CombatUnit] = []
	for c: Vector2i in ally_cells:
		units.append(_make_unit(CombatUnit.Kind.WARRIOR, true, c))
	var enemy_archer: CombatUnit = _make_unit(CombatUnit.Kind.ARCHER, false, archer_cell)
	units.append(enemy_archer)
	turns.start(units, actions.dice)
	actions.initialize(units, turns)
	for r: Vector2i in rocks:
		g.props.append(CombatGrid.Prop.new(r, "rock"))
	turns.current_unit = enemy_archer
	return {"grid": g, "turns": turns, "actions": actions, "units": units, "archer": enemy_archer}


func _free_fixture(f: Dictionary) -> void:
	for u: CombatUnit in f["units"]:
		u.free()


func _test_enemy_archer_ai() -> void:
	var ai: CombatEnemyAi = CombatEnemyAi.new()
	# 1) 가장 가까운 대상이 가려져도 현재 칸에서 다른 대상을 쏠 수 있으면 이동하지 않고 그 대상을 쏜다.
	var f1: Dictionary = _setup_ai_fixture(Vector2i(5, 5), [Vector2i(2, 5), Vector2i(5, 1)], [Vector2i(3, 5)])
	var archer1: CombatUnit = f1["archer"]
	await ai.play_turn(archer1, f1["actions"])
	_check(archer1.cell == Vector2i(5, 5) and archer1.action_left == 0,
		"AI 기준 2: 가장 가까운 대상이 가려져도 현재 칸에서 다른 대상을 쏠 수 있으면 제자리 공격")
	_free_fixture(f1)

	# 2) 현재 칸에서 쏠 수 있는 대상이 없고 이동 범위 안에 쏠 수 있는 칸이 있으면 이동해 쏜다.
	var f2: Dictionary = _setup_ai_fixture(Vector2i(5, 5), [Vector2i(1, 5)], [Vector2i(3, 5)])
	var archer2: CombatUnit = f2["archer"]
	await ai.play_turn(archer2, f2["actions"])
	_check(archer2.cell != Vector2i(5, 5) and archer2.action_left == 0,
		"AI 기준 1: 현재 칸에서 가려지면 이동 범위 안 사격 가능한 칸으로 이동해 쏨")
	_free_fixture(f2)

	# 3) 긴 벽을 돌아가느라 여러 턴이 걸려도 매 턴 경로를 따라 진행하며 순환·왕복 없이 실제 공격한다.
	var walls: Array[Vector2i] = []
	for y: int in range(0, 8):
		walls.append(Vector2i(5, y))
	var f3: Dictionary = _setup_ai_fixture(Vector2i(7, 1), [Vector2i(2, 1)], [], walls)
	# 무너진 벽은 옆 칸과의 사이가 비어 있으므로 칸을 채우는 집으로 이어진 벽을 세운다.
	for cell: Vector2i in walls:
		(f3["grid"] as CombatGrid).scenery_kinds[cell] = "cottage"
	var archer3: CombatUnit = f3["archer"]
	var visited: Array[Vector2i] = [archer3.cell]
	var revisited: bool = false
	for _turn: int in range(6):
		archer3.refill_turn_resources()
		(f3["turns"] as CombatTurns).current_unit = archer3
		await ai.play_turn(archer3, f3["actions"])
		if archer3.action_left == 0:
			break
		if archer3.cell in visited:
			revisited = true
		visited.append(archer3.cell)
	_check(not revisited and visited.size() > 1 and archer3.action_left == 0,
		"AI 기준 3·5: 여러 턴이 걸려도 제자리 종료·왕복 없이 사격 가능한 칸 경로로 진행해 공격")
	_free_fixture(f3)

	# 4) 사격 가능한 칸으로 가는 경로가 없고 이동 가능한 칸도 없으면 제자리 종료 예외 허용.
	var box_walls: Array[Vector2i] = [Vector2i(4, 5), Vector2i(6, 5), Vector2i(5, 4), Vector2i(5, 6),
		Vector2i(4, 4), Vector2i(6, 4), Vector2i(4, 6), Vector2i(6, 6)]
	var f4: Dictionary = _setup_ai_fixture(Vector2i(5, 5), [Vector2i(1, 5)], [], box_walls)
	var archer4: CombatUnit = f4["archer"]
	await ai.play_turn(archer4, f4["actions"])
	_check(archer4.cell == Vector2i(5, 5) and archer4.action_left == 1,
		"AI 기준 4: 이동 가능한 칸이 전혀 없는 불가피한 경우 제자리 종료 허용")
	_free_fixture(f4)


func _test_ui_preview_and_selection_block() -> void:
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
	var map: CombatMap = battle.get_node("Map") as CombatMap
	var hud: CombatTurnHud = battle.get_node("UI/TurnHud") as CombatTurnHud
	var selection: CombatSelection = battle.get("selection") as CombatSelection
	var archer: CombatUnit = units[1]
	var enemy: CombatUnit = units[2]
	archer.cell = Vector2i(1, 4)
	enemy.cell = Vector2i(5, 4)
	actions.grid.props.clear()
	actions.create_prop(Vector2i(3, 4), "rock")
	turns.current_unit = archer
	battle.call("_update_turn_ui")
	await process_frame
	_check(enemy.is_cover_blocked, "직사 엄폐에 막힌 적은 회색 표시(is_cover_blocked)")
	# 막힌 적 클릭 시 선택·미리보기 없음 (칸 윗면 마름모 적중 좌표로 확인, #735)
	var enemy_world: Vector2 = map.to_global(map.map_to_surface(enemy.cell))
	var enemy_screen: Vector2 = battle.get_canvas_transform() * enemy_world
	_check(map.contains_surface(enemy.cell, map.to_local(enemy_world)),
		"테스트 클릭 좌표가 적 칸 윗면 마름모 안에 적중함")
	var click: InputEventMouseButton = InputEventMouseButton.new()
	click.position = enemy_screen
	click.global_position = enemy_screen
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	battle.call("_unhandled_input", click)
	await process_frame
	_check(selection.preview_target == null and archer.action_left == 1,
		"엄폐에 막힌 적은 좌클릭으로 선택·미리보기 불가")
	# 가리키면 막는 것 앞에서 점줄과 까닭을 보인다
	battle.call("_hover_cover", enemy_screen, enemy_world, enemy)
	var tip: PanelContainer = hud.get("_cover_tooltip") as PanelContainer
	var tip_label: Label = hud.get("_cover_tooltip_label") as Label
	_check(_beam(map) == "cut" and tip.visible and tip_label.text == "바위에 가려짐", "막힌 적을 가리키면 끊긴 점줄과 까닭을 보임")
	var view: CombatAimView = map.get("_aim_view") as CombatAimView
	var cover: CombatCover.Result = actions.cover_for_unit(archer, enemy, "attack")
	var bow: Vector2 = map.map_to_surface(archer.cell) + CombatPresentation.muzzle(archer, archer.facing_left)
	_check(view.from.is_equal_approx(bow) and view.to.is_equal_approx(bow.lerp(CombatPresentation.body_of(enemy), cover.hit_t)) and cover.hit_t < 1.0
		and view.mark == CombatAimView.NO_MARK, "점줄은 활에서 판정이 막힌 자리까지이고, 맞힐 수 없는 적에는 겹화살표가 없음")
	var focus: PackedVector2Array = map.aim_focus_on_screen()
	_check(focus.size() == 2 and focus[1].is_equal_approx(map.get_global_transform_with_canvas() * CombatPresentation.body_of(enemy)),
		"막혔어도 겨눈 적의 몸까지 결과 창이 가리는지 봄")
	_check(not view.dots().is_empty() and _hidden_by_aim(view, units).is_empty(), "점줄과 ×가 유닛을 덮지 않음")
	var marks: Array = map.get("_aim_marks")
	_check(marks.map(func(mark: Node2D) -> Vector2i: return map.local_to_map(mark.position)) == [actions.grid.props[0].cell],
		"막는 바위가 선 칸에 붉은 테두리를 두른다: %s" % [marks])
	# 행동을 쓴 뒤에도 가려진 적은 회색이므로 까닭은 남는다.
	archer.action_left = 0
	battle.call("_update_turn_ui")
	_check(enemy.is_cover_blocked and _beam(map) == "cut" and tip.visible, "행동을 썼어도 가려진 적의 까닭은 보임")
	battle.set("_threat_unit", enemy)
	battle.call("_refresh_threat")
	_check(not (map.get("_threat_overlays") as Array).is_empty(), "쏠 수 없을 때는 가려진 적의 공격 범위를 숨기지 않음")
	battle.set("_threat_unit", null)
	battle.call("_refresh_threat")
	archer.action_left = 1
	# 바위 제거 뒤 즉시 해제 및 같은 좌표 좌클릭 시 미리보기 선택 가능
	actions.grid.props.clear()
	battle.call("_update_turn_ui")
	await process_frame
	_check(not enemy.is_cover_blocked and _beam(map) == "clear" and not tip.visible,
		"바위가 없어지면 회색과 까닭, 점줄이 사라짐")
	marks = map.get("_aim_marks")
	_check(marks.map(func(mark: Node2D) -> Vector2i: return map.local_to_map(mark.position)) == [enemy.cell]
		and view.mark != CombatAimView.NO_MARK and view.mark.y <= enemy.position.y + enemy.overhead_rect().position.y,
		"맞힐 수 있으면 적의 발밑 칸과 HP 바 위 겹화살표로 알림")
	battle.call("_unhandled_input", click)
	await process_frame
	_check(selection.preview_target == enemy,
		"바위 제거 뒤 같은 좌표 좌클릭 시 적 대상 미리보기 선택 가능")
	# 고른 뒤에는 마우스가 다른 곳에 있어도 남고, 쏘기 시작하면 모두 거둔다.
	battle.call("_hover_cover", Vector2(4, 4), Vector2(-999, -999), null)
	_check(_beam(map) == "clear" and view.mark != CombatAimView.NO_MARK, "고른 적은 마우스를 떼어도 겨눈 채로 남음")
	battle.set("_threat_unit", enemy)
	battle.call("_refresh_threat")
	_check((map.get("_threat_overlays") as Array).is_empty(), "겨누는 적의 공격 범위는 겨누는 동안 숨김")
	battle.set("_portrait_hover_unit", enemy)
	battle.call("_refresh_threat")
	_check(not (map.get("_threat_overlays") as Array).is_empty(), "순서 초상으로 묻는 공격 범위는 그대로 보임")
	battle.set("_portrait_hover_unit", null)
	# 앞 판정의 남은 결과 창은 새로 겨눈 적을 가릴 때만 거둔다.
	var dice_view: CombatDiceRollView = battle.dice_view
	var roll_result: CombatChecks.RollResult = CombatChecks.RollResult.new()
	roll_result.rolls = [15] as Array[int]
	roll_result.total = 15
	dice_view.call("_begin", CombatDiceRoll.hit(archer, 20, roll_result, 0, 4))
	dice_view.set("_tumbling", false)
	for covering: bool in [false, true]:
		dice_view.set("_backdrop_rect", Rect2(enemy_screen - Vector2(20, 30) if covering else Vector2(-200, -200), Vector2(40, 40)))
		battle.call("_hover_cover", enemy_screen, enemy_world, enemy)
		var fade: Tween = dice_view.get("_fade")
		_check((fade != null and fade.is_valid()) == covering, "남은 결과 창은 겨눈 적을 가리면 거두고 아니면 둠: %s" % covering)
	dice_view.hide()
	actions.busy = true
	battle.call("_refresh_cover_hover")
	battle.call("_refresh_threat")
	_check(_beam(map) == "none" and (map.get("_aim_marks") as Array).is_empty(), "쏘기 시작하면 표시를 거둠")
	_check((map.get("_threat_overlays") as Array).is_empty(), "쏘는 동안에도 겨눈 적의 공격 범위는 켜지지 않음")
	actions.busy = false
	battle.set("_threat_unit", null)
	battle.call("_refresh_threat")
	# 적이 포인터 밖으로 이동하면 저장된 화면 좌표로 다시 판정해 표시와 까닭을 지움
	enemy.cell = Vector2i(6, 4)
	battle.call("_update_turn_ui")
	await process_frame
	selection.clear_preview()
	battle.call("_hover_cover", enemy_screen, enemy_world, null)
	_check(_beam(map) == "none" and not tip.visible,
		"적이 포인터 위치에서 벗어나고 고른 것도 없으면 표시와 까닭이 지워짐")
	# 바람 활을 끼면 막힌 표시 대신 엄폐를 넘는 곡선을 보이고, 빼면 되돌아온다(unique-items.md 22번 UI)
	enemy.cell = Vector2i(5, 4)
	actions.create_prop(Vector2i(3, 4), "rock")
	battle.call("_update_turn_ui")
	await process_frame
	battle.call("_hover_cover", enemy_screen, enemy_world, enemy)
	_check(enemy.is_cover_blocked and _beam(map) == "cut"
		and tip.visible and tip_label.text == "바위에 가려짐",
		"바람 활 장착 전 바위 뒤 적에게 엄폐 회색조·끊긴 점줄·사유 툴팁 표시")
	var loot: CombatLoot = battle.get("loot") as CombatLoot
	var prev_weapon: Dictionary = archer.weapon
	archer.weapon = loot.make_item("wind_bow", {"attack_bonus": 1, "damage_bonus": 1})
	battle.call("_update_turn_ui")
	_check(_beam(map) == "none", "바람 활은 사거리가 1 줄어 네 칸 떨어진 적을 겨누지 못함")
	archer.cell = Vector2i(2, 4)
	battle.call("_update_turn_ui")
	await process_frame
	_check(not enemy.is_cover_blocked and _beam(map) == "clear" and not tip.visible,
		"바람 활 장착 시 회색조와 까닭, 점줄 없이 맞힐 적으로 짚음")
	battle.call("_unhandled_input", click)
	await process_frame
	_check(selection.preview_target == enemy, "바람 활 장착 시 바위 뒤 적을 좌클릭으로 선택 가능")
	selection.clear_preview()
	archer.weapon = prev_weapon
	archer.cell = Vector2i(1, 4)
	battle.call("_update_turn_ui")
	await process_frame
	battle.call("_hover_cover", enemy_screen, enemy_world, enemy)
	_check(enemy.is_cover_blocked and _beam(map) == "cut"
		and tip.visible and tip_label.text == "바위에 가려짐",
		"바람 활 해제 시 엄폐 회색조·끊긴 점줄·차단 사유 툴팁 복구")
	battle.call("_unhandled_input", click)
	await process_frame
	_check(selection.preview_target == null, "바람 활 해제 시 바위 뒤 적은 다시 선택 불가")
	await _check_aimed_cell_hover(battle, archer, enemy)
	await _check_target_marks(battle, units[0], archer, enemy)
	_check_aim_behind_units(battle, units, archer)
	await _check_beam_gone_while_shooting(battle, archer, enemy)
	battle.queue_free()
	await process_frame


## 칸을 겨누는 동작과 효시도 기본 공격처럼 막힌 칸과 적에 이유와 점줄을 보인다(#1202). 궁수 (1, 4), 바위 (3, 4), 적 (5, 4)이다.
func _check_aimed_cell_hover(battle: Node2D, archer: CombatUnit, enemy: CombatUnit) -> void:
	var map: CombatMap = battle.get_node("Map") as CombatMap
	var hud: CombatTurnHud = battle.get_node("UI/TurnHud") as CombatTurnHud
	var selection: CombatSelection = battle.get("selection") as CombatSelection
	var tip: PanelContainer = hud.get("_cover_tooltip") as PanelContainer
	var tip_label: Label = hud.get("_cover_tooltip_label") as Label
	archer.potions.assign(["oil_bottle"])
	for action: String in ["trick_arrow", "firework_arrow", "oil_throw", "oil_bottle", "whistle"]:
		battle.call("_on_action_selected", action)
		await _hover_cell(battle, Vector2i(5, 4) if action == "whistle" else Vector2i(4, 4))
		_check(_beam(map) == "cut" and tip.visible and tip_label.text == "바위에 가려짐",
			"%s: 막힌 곳에 올리면 이유와 막는 곳까지의 점줄" % action)
		_check(enemy.is_cover_blocked == (CombatGrid.distance(archer.cell, enemy.cell) <= CombatActionRules.aim_range(archer, action) or action == "whistle"), "%s: 사거리 안의 가려진 적만 회색" % action)
		if action == "whistle":
			continue
		_check(battle.get("actions").can_use(archer, action), "%s: 일부 칸만 막혔으면 쓸 수 있음" % action)
		await _hover_cell(battle, Vector2i(3, 6))
		_check(_beam(map) == "clear" and not tip.visible, "%s: 보이는 칸은 줄 없이 칸만 칠함" % action)
		await _hover_cell(battle, archer.cell)
		_check(_beam(map) == "none" and not tip.visible, "%s: 자기 칸에는 표시가 없음" % action)
		await _hover_cell(battle, Vector2i(9, 9))
		_check(_beam(map) == "none" and not tip.visible, "%s: 사거리 밖에는 표시가 없음" % action)
		battle.call("_select_aim_cell", Vector2i(4, 4))
		battle.call("_select_aim_cell", Vector2i(4, 4))
		_check(archer.action_left == 1 and archer.bonus_action_left == 1 and Vector2i(4, 4) not in battle.get("action_range_cells"),
			"%s: 막힌 칸은 두 번 눌러도 쓰지 않음" % action)
	battle.call("_on_action_selected", "firework_arrow")
	battle.call("_select_aim_cell", Vector2i(4, 5))
	_check(selection.preview_cell == Vector2i(4, 5) and Vector2i(5, 4) in battle.get("action_range_cells") and not enemy.is_cover_blocked,
		"폭죽 화살로 고른 폭발 범위 안의 적은 가려졌어도 회색이 아님")


## 앞의 적에게 막힐 때, 어느 쪽 몇 칸이든 점줄과 ×가 앞의 적·뒤의 적·쏘는 유닛을 덮지 않는다.
func _check_aim_behind_units(battle: Node2D, units: Array[CombatUnit], archer: CombatUnit) -> void:
	var map: CombatMap = battle.get_node("Map") as CombatMap
	var actions: CombatActions = battle.get("actions") as CombatActions
	var selection: CombatSelection = battle.get("selection") as CombatSelection
	actions.grid.props.clear()
	actions.grid.heights.clear()
	(battle.get("turns") as CombatTurns).current_unit = archer
	archer.action_left = 1
	var enemies: Array[CombatUnit] = units.filter(func(unit: CombatUnit) -> bool: return not unit.is_ally)
	for unit: CombatUnit in units:
		unit.cell = Vector2i(units.find(unit), 0)
	archer.cell = Vector2i(6, 6)
	var cut: int = 0
	var crossed: int = 0
	var lined: int = 0
	var plain: CombatUnit.Kind = enemies[0].kind
	for kind: CombatUnit.Kind in [plain, CombatUnit.Kind.FOG_SPIDER, CombatUnit.Kind.MOTHER_SPIDER, CombatUnit.Kind.SCRAP_ROBOT_1000, CombatUnit.Kind.SCRAP_ROBOT_2000, CombatUnit.Kind.SCRAP_ROBOT_3000] as Array[CombatUnit.Kind]:
		enemies[0].kind = kind
		enemies[0].call("_ready")
		for way: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(-1, -1), Vector2i(1, -1), Vector2i(-1, 1)] as Array[Vector2i]:
			for near: int in [1, 2]:
				enemies[0].cell = archer.cell + way * near
				enemies[1].cell = archer.cell + way * (near + 1)
				selection.clear_preview()
				battle.call("_on_action_selected", "attack")
				battle.call("_update_turn_ui")
				var world: Vector2 = map.to_global(map.map_to_surface(enemies[1].cell))
				battle.call("_hover_cover", battle.get_canvas_transform() * world, world, enemies[1])
				if _beam(map) != "cut":
					continue
				cut += 1
				crossed += int((map.get("_aim_view") as CombatAimView).cross_point() != CombatAimView.NO_MARK)
				lined += int(not (map.get("_aim_view") as CombatAimView).dots().is_empty())
				var hidden: Array[CombatUnit] = _hidden_by_aim(map.get("_aim_view") as CombatAimView, units)
				_check(hidden.is_empty(), "종류 %d %s %d칸: 점줄이 유닛을 덮지 않음 %s" % [kind, way, near, hidden])
	enemies[0].kind = plain
	enemies[0].call("_ready")
	# 밀려나는 유닛이 ×가 있던 자리로 들어오면 비켜난다.
	var view: CombatAimView = map.get("_aim_view") as CombatAimView
	var stood: Vector2 = enemies[0].position
	enemies[0].position += view.cross_point() - (stood + enemies[0].body_center())
	_check(_hidden_by_aim(view, units).is_empty(), "유닛이 움직이면 ×를 다시 정함")
	enemies[0].position = stood
	# 바로 옆에서 막혀 칸 안에만 ×가 있다가, 막던 유닛이 비켜 가면 점줄이 돌아온다.
	enemies[0].cell = archer.cell + Vector2i(1, 0)
	enemies[1].cell = archer.cell + Vector2i(3, 0)
	battle.call("_update_turn_ui")
	var beyond: Vector2 = map.to_global(map.map_to_surface(enemies[1].cell))
	battle.call("_hover_cover", battle.get_canvas_transform() * beyond, beyond, enemies[1])
	_check(_beam(map) == "cut" and view.dots().is_empty() and view.cross_point() != CombatAimView.NO_MARK, "붙어 서면 막는 칸 안에 ×만 있음")
	var beside: Vector2 = enemies[0].position
	enemies[0].position += Vector2(200, 0)
	_check(not view.dots().is_empty(), "막던 유닛이 비켜 가면 점줄이 돌아옴")
	enemies[0].position = beside
	_check(cut >= 72 and crossed == cut and lined >= 24, "막히면 어느 방향이든 ×가 있음: 막힘 %d, × %d, 점줄 %d" % [cut, crossed, lined])


## 유닛·상자를 실제로 쏘는 동안에는 화살이 나는 내내 겨눈 표시가 없다.
func _check_beam_gone_while_shooting(battle: Node2D, archer: CombatUnit, enemy: CombatUnit) -> void:
	var map: CombatMap = battle.get_node("Map") as CombatMap
	var actions: CombatActions = battle.get("actions") as CombatActions
	actions.dice = CombatDice.new()
	enemy.hit_points = 1000
	enemy.reaction_left = 0
	enemy.cell = Vector2i(9, 9)
	archer.cell = Vector2i(5, 5)
	actions.grid.props.clear()
	var crate: CombatGrid.Prop = actions.create_prop(Vector2i(7, 5), "crate")
	(battle.get("turns") as CombatTurns).current_unit = archer
	for at_crate: bool in [true, false]:
		if not at_crate:
			actions.grid.props.clear()
			enemy.cell = Vector2i(7, 5)
		archer.action_left = 1
		battle.call("_on_action_selected", "attack")
		await _hover_cell(battle, Vector2i(7, 5))
		_check(_beam(map) == "clear", "쏘기 전에는 겨눈 표시가 있음")
		var command: CombatSelection.Command = CombatSelection.Command.new()
		command.kind = CombatSelection.Command.Kind.PROP if at_crate else CombatSelection.Command.Kind.TARGET
		command.action = "attack"
		if at_crate:
			command.prop = crate
		else:
			command.target = enemy
		var seen: Array[String] = []
		var watch: Callable = func() -> void:
			if actions.busy:
				seen.append("표시" if _beam(map) != "none" or not (map.get("_aim_marks") as Array).is_empty() else "")
		process_frame.connect(watch)
		await battle.call("_execute_command", archer, command)
		process_frame.disconnect(watch)
		_check(not seen.is_empty() and "표시" not in seen, "%s 쏘는 동안 겨눈 표시가 없음: %d장" % ["상자를" if at_crate else "적을", seen.size()])


## 명중률 표는 화면 위쪽 적을 겨눌 때도 공격하는 유닛을 덮지 않고, 근접 공격도 고른 적을 발밑 칸과 겹화살표로 짚는다.
func _check_target_marks(battle: Node2D, warrior: CombatUnit, archer: CombatUnit, enemy: CombatUnit) -> void:
	var map: CombatMap = battle.get_node("Map") as CombatMap
	var tag: CombatAimTag = (battle.get_node("UI/TurnHud") as CombatTurnHud).aim_tag
	var selection: CombatSelection = battle.get("selection") as CombatSelection
	var turns: CombatTurns = battle.get("turns") as CombatTurns
	(battle.get("actions") as CombatActions).grid.props.clear()
	archer.cell = Vector2i(7, 7)
	enemy.cell = Vector2i(5, 5)
	warrior.cell = Vector2i(5, 6)
	battle.call("_on_action_selected", "attack")
	battle.call("_hover_cover", Vector2(4, 4), Vector2(-999, -999), null)
	battle.call("preview_enemy", enemy)
	battle.call("_update_turn_ui")
	await process_frame
	await process_frame
	var ends: PackedVector2Array = battle.call("_actor_on_screen")
	_check(tag.visible and ends.size() == 2 and range(11).all(func(step: int) -> bool:
		return not tag.get_global_rect().has_point(ends[0].lerp(ends[1], step / 10.0))), "명중률 표가 공격하는 유닛을 덮지 않음: %s %s" % [tag.get_global_rect(), ends])
	# 밀려나 미끄러지는 중이어도 도착할 칸을 겨눈다.
	var aim: CombatAimView = map.get("_aim_view") as CombatAimView
	var aimed: Vector2 = aim.mark
	enemy.position += Vector2(-14, 9)
	battle.call("_refresh_cover_hover")
	_check(aim.mark == aimed, "미끄러지는 적은 도착할 칸에서 겨눔")
	enemy.position -= Vector2(-14, 9)
	# 왼쪽 적을 고른 채 오른쪽 적을 스쳐도 몸은 고른 쪽을 본다.
	var passing: CombatUnit = (battle.get("units") as Array[CombatUnit]).filter(func(unit: CombatUnit) -> bool: return not unit.is_ally and unit != enemy)[0]
	enemy.cell = Vector2i(5, 8)
	passing.cell = Vector2i(8, 5)
	battle.call("_update_turn_ui")
	battle.call("preview_enemy", enemy)
	_check(archer.looks_left(), "왼쪽 적을 고르면 왼쪽을 봄")
	var passing_world: Vector2 = map.to_global(map.map_to_surface(passing.cell))
	battle.call("_hover_cover", battle.get_canvas_transform() * passing_world, passing_world, passing)
	_check(aim.mark.x > archer.position.x and archer.looks_left(), "다른 적을 스쳐도 고른 쪽을 계속 봄")
	battle.call("_hover_cover", Vector2(4, 4), Vector2(-999, -999), null)
	enemy.cell = Vector2i(5, 5)
	passing.cell = Vector2i(12, 12)
	selection.clear_preview()
	turns.current_unit = warrior
	battle.call("_on_action_selected", "attack")
	battle.call("preview_enemy", enemy)
	battle.call("_update_turn_ui")
	await process_frame
	var view: CombatAimView = map.get("_aim_view") as CombatAimView
	_check(_beam(map) == "clear" and view.mark != CombatAimView.NO_MARK
		and (map.get("_aim_marks") as Array).map(func(mark: Node2D) -> Vector2i: return map.local_to_map(mark.position)) == [enemy.cell],
		"근접 공격으로 고른 적에도 발밑 칸과 겹화살표만 붙음")
	selection.clear_preview()
	battle.call("_update_turn_ui")
	_check(not view.visible and (map.get("_aim_marks") as Array).is_empty(), "고른 것을 풀면 표시도 사라짐")


## 겨눈 표시: 없음(none), 맞힐 수 있음(clear), 막힘(cut).
func _beam(map: CombatMap) -> String:
	var view: CombatAimView = map.get("_aim_view") as CombatAimView
	if view != null and view.blocked:
		return "cut"
	return "none" if (map.get("_aim_marks") as Array).is_empty() else "clear"


## 점줄이나 ×가 몸이나 HP 바를 덮은 유닛들.
func _hidden_by_aim(view: CombatAimView, units: Array[CombatUnit]) -> Array[CombatUnit]:
	var pieces: Array[Rect2] = view.dots()
	if view.cross_point() != CombatAimView.NO_MARK:
		pieces.append(Rect2(view.cross_point(), Vector2.ZERO).grow(CombatAimView.CROSS_REACH - 0.5))
	return units.filter(func(unit: CombatUnit) -> bool:
		var overhead: Rect2 = unit.overhead_rect()
		overhead.position += unit.position
		return pieces.any(func(piece: Rect2) -> bool: return overhead.intersects(piece) or _has_ink(unit, piece)))


## 유닛의 지금 그림에서 칠해진 픽셀이 rect(맵 좌표) 안에 있는지. 게임의 covers()를 거치지 않고 센다.
func _has_ink(unit: CombatUnit, rect: Rect2) -> bool:
	var sprite: AnimatedSprite2D = unit.get("_sprite") as AnimatedSprite2D
	var image: Image = sprite.sprite_frames.get_frame_texture(sprite.animation, sprite.frame).get_image()
	var place: Transform2D = unit.transform * sprite.transform
	var area: Rect2 = place.affine_inverse() * rect
	area.position -= sprite.offset
	for y: int in range(maxi(floori(area.position.y), 0), mini(ceili(area.end.y), image.get_height())):
		for x: int in range(maxi(floori(area.position.x), 0), mini(ceili(area.end.x), image.get_width())):
			if image.get_pixel(x, y).a > 0.0:
				return true
	return false


func _hover_cell(battle: Node2D, cell: Vector2i) -> void:
	var map: CombatMap = battle.get_node("Map") as CombatMap
	var motion: InputEventMouseMotion = InputEventMouseMotion.new()
	motion.position = battle.get_canvas_transform() * map.to_global(map.map_to_surface(cell))
	motion.global_position = motion.position
	battle.call("_input", motion)
	await process_frame


func _test_all_nine_stages_opening_cover() -> void:
	var stage_paths: Array[String] = [
		"res://scenes/combat/stages/act1_stage1.tres",
		"res://scenes/combat/stages/act1_stage2.tres",
		"res://scenes/combat/stages/act1_stage3.tres",
		"res://scenes/combat/stages/act2_stage1.tres",
		"res://scenes/combat/stages/act2_stage2.tres",
		"res://scenes/combat/stages/act2_stage3.tres",
		"res://scenes/combat/stages/act3_stage1.tres",
		"res://scenes/combat/stages/act3_stage2.tres",
		"res://scenes/combat/stages/act3_stage3.tres",
	]
	for path: String in stage_paths:
		var stage: CombatStage = load(path) as CombatStage
		var g: CombatGrid = CombatGrid.new()
		g.map_size = stage.map_size
		g.heights = stage.heights.duplicate()
		g.pits = stage.pits.duplicate()
		g.blocked_cells = stage.get_blocked_cells()
		g.trees = stage.tree_cells()
		g.scenery_kinds = stage.scenery_cell_kinds()
		g.water_cells = stage.water_cells.duplicate()
		for c: Vector2i in stage.crate_cells:
			g.props.append(CombatGrid.Prop.new(c, "crate"))
		for c: Vector2i in stage.rock_cells:
			g.props.append(CombatGrid.Prop.new(c, "rock"))
		var warrior: CombatUnit = _make_unit(CombatUnit.Kind.WARRIOR, true, stage.ally_cells[0])
		var archer: CombatUnit = _make_unit(CombatUnit.Kind.ARCHER, true, stage.ally_cells[1])
		var enemy_root: Node = stage.enemies.instantiate()
		var enemies: Array[CombatUnit] = []
		for child: Node in enemy_root.get_children():
			var u: CombatUnit = child as CombatUnit
			u.cell = u.start_cell
			u.hit_points = u.get_max_hit_points()
			enemies.append(u)
		g.units.assign([warrior, archer] + enemies)
		var stands: Array[Vector2i] = [archer.cell]
		stands.append_array(g.reachable_cells(archer, archer.get_movement()).keys())
		var in_range_any: bool = false
		var clear_any: bool = false
		for stand: Vector2i in stands:
			for enemy: CombatUnit in enemies:
				if g.in_range(stand, enemy.cell, archer.get_attack_range()):
					in_range_any = true
					if not CombatCover.check_unit(g, archer, enemy, stand).blocked:
						clear_any = true
						break
			if clear_any:
				break
		_check(not in_range_any or clear_any,
			"스테이지 %s: 1턴 이동 범위 안 사거리 내 적이 엄폐로 전원 차단되지 않음" % path.get_file())
		# 1막 3스테이지는 4방향·이동력 6에서 첫 턴 사선이 모두 막혔다. 대각 이동 4칸과 사거리 4칸이면 바위를 비켜 쏠 자리가 있다.
		if path.get_file() == "act1_stage3.tres":
			_check(in_range_any and clear_any, "1막 3스테이지: 이동력 4·사거리 4에서 바위를 비켜 첫 턴에 쏠 자리가 있음")
		warrior.free()
		archer.free()
		enemy_root.free()


## 나무·벽·집은 모두 싸움터 안에 있다(#1011). 아군과 적이 첫 두 턴에 닿는 칸 사이의 짧은 사선을 하나하나가 가린다.
## 칸을 채우는 집은 2%, 그려진 만큼만 가리는 나무는 1.2%, 무너진 벽은 1.4% 이상이다(cover.md 2-1).
## 지금 가장 적게 가리는 것은 나무 1.33%(3-1), 벽 1.46%(3-2)다.
## 가장자리로 밀려난 장식은 1%도 가리지 못해 여기서 걸린다.
func _test_scenery_stands_in_the_fight() -> void:
	for index: int in range(9):
		var stage: CombatStage = load("res://scenes/combat/stages/act%d_stage%d.tres" % [index / 3 + 1, index % 3 + 1]) as CombatStage
		var g: CombatGrid = CombatGrid.new()
		g.map_size = stage.map_size
		g.heights = stage.heights.duplicate()
		g.pits = stage.pits.duplicate()
		g.blocked_cells = stage.get_blocked_cells()
		g.trees = stage.tree_cells()
		g.scenery_kinds = stage.scenery_cell_kinds()
		for cell: Vector2i in stage.crate_cells:
			g.props.append(CombatGrid.Prop.new(cell, "crate"))
		for cell: Vector2i in stage.rock_cells:
			g.props.append(CombatGrid.Prop.new(cell, "rock"))
		var units: Array[CombatUnit] = [
			_make_unit(CombatUnit.Kind.WARRIOR, true, stage.ally_cells[0]),
			_make_unit(CombatUnit.Kind.ARCHER, true, stage.ally_cells[1])]
		var enemy_root: Node = stage.enemies.instantiate()
		for unit: CombatUnit in enemy_root.get_children():
			unit.cell = unit.start_cell
			units.append(unit)
		g.units.assign(units)
		var ally_reach: Dictionary[Vector2i, bool] = {}
		var enemy_reach: Dictionary[Vector2i, bool] = {}
		for unit: CombatUnit in units:
			var reach: Dictionary[Vector2i, bool] = ally_reach if unit.is_ally else enemy_reach
			reach[unit.cell] = true
			for cell: Vector2i in g.reachable_cells(unit, unit.get_movement() * 2):
				reach[cell] = true
		var lines: int = 0
		var hidden: Dictionary[Vector2i, int] = {}
		for from: Vector2i in enemy_reach:
			for to: Vector2i in ally_reach:
				# 사선이 수만 개라 다섯 줄에 하나만 고르게 뽑는다.
				if (from.x + from.y * 3 + to.x * 2 + to.y) % 5 != 0 or from == to or CombatGrid.distance(from, to) > 6:
					continue
				lines += 1
				var cover: CombatCover.Result = CombatCover.evaluate(g, from, 2, to, 2, false)
				if not cover.blocked:
					continue
				for anchor: Vector2i in stage.scenery:
					if Rect2i(anchor, CombatStage.SCENERY_SIZE[stage.scenery[anchor]]).has_point(cover.blocking_cells[0]):
						hidden[anchor] = hidden.get(anchor, 0) + 1
		for anchor: Vector2i in stage.scenery:
			var needed: float = {"cottage": 0.02, "tree": 0.012, "ruin_wall": 0.014}[stage.scenery[anchor]]
			_check(hidden.get(anchor, 0) >= lines * needed, "%d-%d %s %s가 교전 사선을 가림: %d/%d" % [
				index / 3 + 1, index % 3 + 1, stage.scenery[anchor], anchor, hidden.get(anchor, 0), lines])
		units[0].free()
		units[1].free()
		enemy_root.free()
