extends SceneTree
## 아홉 번째 목숨(#848). 유니크 아이템 검증 기준 37~42번.

const ScriptedDice = preload("res://tests/scripted_dice.gd")
const BattleScene = preload("res://scenes/combat/battle.tscn")

var failures: int = 0


func _initialize() -> void:
	create_timer(15.0).timeout.connect(func() -> void:
		push_error("Combat unique shared: timeout")
		quit(1)
	)
	_run.call_deferred()


func _check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)


func _run() -> void:
	var directory: String = "user://tests/ninth-life/%d" % OS.get_process_id()
	DirAccess.make_dir_recursive_absolute(directory)
	GameSave.path = directory + "/save.bin"
	var battle = BattleScene.instantiate()
	root.add_child(battle)
	var warrior: CombatUnit = battle.party[0]
	var archer: CombatUnit = battle.party[1]
	var actions: CombatActions = battle.actions
	var loot: CombatLoot = battle.loot
	var name: String = CombatLoot.NINTH_LIFE
	var armor: Dictionary = loot.make_item(name)
	_check(loot.can_equip(warrior, armor) and loot.can_equip(archer, armor),
		"전사와 궁수 모두 착용할 수 있다.")
	_check(loot.is_valid_item(armor) and loot.is_valid_item(loot.make_item(name, {"used": 1}))
		and not loot.is_valid_item(loot.make_item(name, {"used": 2}))
		and not loot.is_valid_item(loot.make_item(name, {"used": true})),
		"저장 검사는 정수 0·1만 받는다.")
	var base_hp: int = warrior.get_max_hit_points()
	var base_ac: int = warrior.get_armor_class()
	var archer_base_hp: int = archer.get_max_hit_points()
	var archer_base_ac: int = archer.get_armor_class()
	_check(loot.receive(warrior, armor) and loot.receive(archer, loot.make_item(name)),
		"전사와 궁수의 장비 칸에 장착할 수 있다.")
	_check(warrior.get_max_hit_points() == base_hp and warrior.get_armor_class() == base_ac
		and archer.get_max_hit_points() == archer_base_hp and archer.get_armor_class() == archer_base_ac,
		"최대 HP와 방어에 가산이 없다.")
	var logs: Array[String] = []
	actions.logged.connect(logs.append)
	ScriptedDice.arrange_turns(battle.turns, actions.units, [warrior, archer])
	var enemy: CombatUnit = actions.units[2]
	actions.apply_status(enemy, warrior, "burn")
	actions.apply_status(enemy, warrior, "poison")
	actions.resolution.damage(archer, archer.hit_points)
	_check(CombatLoot.ninth_life_used(archer.armor) and archer.hit_points == ceili(archer_base_hp / 2.0)
		and not CombatLoot.ninth_life_used(warrior.armor),
		"같은 아이템의 두 인스턴스는 각각 한 번 작동한다.")
	actions.resolution.damage(archer, archer.hit_points)
	warrior.hit_points = 1
	actions.dice = ScriptedDice.new([4], [4])
	actions.status_clock.on_turn_started(warrior)
	var dice_problems: Array[String] = ScriptedDice.finish()
	_check(dice_problems.is_empty(), "화상 틱 뒤 독 주사위를 굴리지 않는다: %s" % [dice_problems])
	_check(warrior.hit_points == ceili(base_hp / 2.0) and not actions.is_over(),
		"마지막 아군도 패배보다 먼저 최대 HP의 절반으로 부활한다.")
	_check(warrior.status_effects.is_empty() and not warrior.is_stunned and not warrior.fallen,
		"부활은 화상과 독을 제거한다.")
	_check(loot.describe(warrior.armor).contains("사용됨") and loot.icon_path(warrior.armor).get_file() == "ninth_life_used.png"
		and not logs.filter(func(line: String) -> bool: return "부활" in line).is_empty(),
		"사용됨 설명과 사용된 아이콘, 부활 로그가 있다.")
	var hud: CombatTurnHud = battle.hud
	hud.show_unit(warrior)
	_check("아홉 번째 목숨 · 사용됨" in hud.status_text(),
		"전투 HUD가 장착 방어구의 사용 상태를 표시한다.")
	var prep: CombatPreparation = battle.preparation
	var no_rewards: Array[Dictionary] = []
	prep.open_rewards(loot, battle.party, no_rewards, false, false)
	var cell: Button = prep.find_child("Armor0", true, false) as Button
	_check(cell != null and "사용됨" in cell.tooltip_text and cell.icon != null
		and cell.has_theme_color_override("icon_normal_color"),
		"정비 장비 칸의 설명과 아이콘에 사용 상태가 보인다.")
	if cell != null:
		cell.pressed.emit()
		var detail: TextureRect = prep.find_child("DetailIcon", true, false) as TextureRect
		_check(detail != null and detail.modulate != Color.WHITE and _has_used_label(detail.get_parent()),
			"정비 상세에 사용 상태가 보인다.")
	prep.hide()
	# 한 런에 같은 유니크는 하나뿐이라 저장에는 전사의 것만 남긴다(#1169).
	archer.armor = {}
	loot.earned_uniques.assign([name])
	var saved: Dictionary = {"combat": battle.combat_state()}
	_check(GameSave.write(1, 1, saved) == OK, "전투 상태를 파일에 저장한다.")
	_check(battle.restore_save(GameSave.read().get("sections", {})) and CombatLoot.ninth_life_used(warrior.armor),
		"저장한 전투 복원 뒤에도 사용됨이 남는다.")
	battle._start_stage(true)
	_check(CombatLoot.ninth_life_used(warrior.armor) and warrior.hit_points > 0,
		"다음 막을 시작해도 사용됨이 남는다.")
	warrior.armor = loot.make_item(name)
	var unspent_state: Dictionary = battle.combat_state()
	_check(battle.restore_combat(unspent_state), "미사용 장비가 들어 있는 전투 상태를 읽는다.")
	actions.resolution.damage(warrior, warrior.hit_points)
	_check(CombatLoot.ninth_life_used(warrior.armor)
		and not CombatLoot.ninth_life_used(unspent_state["units"][0]["armor"]),
		"부활 소모가 복원에 사용한 원본 상태를 바꾸지 않는다.")
	actions.resolution.damage(warrior, warrior.hit_points)
	_check(warrior.hit_points == 0, "사용됨 방어구는 다시 부활시키지 않는다.")
	archer.armor = loot.make_item(name)
	_check(loot.unequip_armor(warrior) and CombatLoot.ninth_life_used(loot.bag.back()),
		"사용됨 방어구를 가방에 보관할 수 있다.")
	var drops: Array[Dictionary] = []
	battle.preparation.state.open(loot, battle.party, drops, false, false)
	_check(battle.preparation.state.discard_bag_item(loot.bag.size() - 1),
		"사용됨 방어구를 가방에서 버릴 수 있다.")
	var pit: Vector2i = archer.cell + Vector2i(1, 0)
	actions.grid.pits.append(pit)
	actions.resolution.land(archer, pit)
	_check(archer.hit_points == 0 and not CombatLoot.ninth_life_used(archer.armor),
		"낭떠러지 낙사는 부활을 쓰지 않는다.")
	_test_rock_preview()
	var no_ninth_life: CombatLoot = CombatLoot.new({
		"bag_limit": 12, "potion_limit": 3, "extra_drop_chance": 0.0,
		"items": [loot.definition("trial_armor")],
	})
	var unknown: Dictionary = loot.make_item(name, {"used": 1})
	_check(no_ninth_life.icon_path(unknown).is_empty() and no_ninth_life.effect_description_of(unknown).is_empty(),
		"카탈로그에 없는 아이템은 빈 설명과 경로를 돌려준다.")
	GameSave.delete()
	DirAccess.remove_absolute(directory)
	battle.queue_free()
	await process_frame
	print("Combat unique shared: %d failures" % failures)
	quit(0 if failures == 0 else 1)


func _has_used_label(node: Node) -> bool:
	if node is Label and "사용됨" in (node as Label).text:
		return true
	for child: Node in node.get_children():
		if _has_used_label(child):
			return true
	return false


func _test_rock_preview() -> void:
	var attacker: CombatUnit = CombatUnit.new()
	attacker.is_ally = false
	attacker.cell = Vector2i(3, 3)
	var target: CombatUnit = CombatUnit.new()
	target.is_ally = true
	target.cell = Vector2i(5, 3)
	target.hit_points = 4
	var units: Array[CombatUnit] = [attacker, target]
	var actions: CombatActions = CombatActions.new()
	actions.initialize(units, CombatTurns.new())
	target.armor = actions.loot.make_item(CombatLoot.NINTH_LIFE)
	var rock: CombatGrid.Prop = actions.create_prop(Vector2i(4, 3), "rock")
	var unused: CombatProps.RockRoll = actions.preview_rock(attacker, rock)
	_check(unused.steps[0].push and actions.props.rock_stun_risk(target)
		and not CombatLoot.ninth_life_used(target.armor) and target.hit_points == 4,
		"바위 미리보기는 부활 뒤 밀기와 기절 위험을 표시하며 실제 상태를 바꾸지 않는다.")
	target.armor["stats"]["used"] = 1
	var used: CombatProps.RockRoll = actions.preview_rock(attacker, rock)
	_check(not used.steps[0].push and used.reason == "전투가 끝나 멈춤" and not actions.props.rock_stun_risk(target),
		"소모된 방어구는 바위의 패배와 기절 위험 미리보기에 영향을 주지 않는다.")
	target.armor["stats"]["used"] = 0
	actions.grid.heights[Vector2i(5, 3)] = 5
	actions.resolution.land(target, Vector2i(6, 3))
	_check(CombatLoot.ninth_life_used(target.armor) and target.hit_points > 0,
		"높이 차가 있는 바닥으로 떨어져 치명 피해를 받으면 부활한다.")
	attacker.free()
	target.free()
