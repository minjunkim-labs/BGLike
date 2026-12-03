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
	warrior.armor = armor
	archer.armor = loot.make_item(name)
	_check(warrior.get_max_hit_points() == base_hp and warrior.get_armor_class() == base_ac,
		"최대 HP와 방어에 가산이 없다.")
	var logs: Array[String] = []
	actions.logged.connect(logs.append)
	ScriptedDice.arrange_turns(battle.turns, actions.units, [warrior, archer])
	var enemy: CombatUnit = actions.units[2]
	actions.apply_status(enemy, warrior, "burn")
	actions.apply_status(enemy, warrior, "poison")
	actions._damage(archer, archer.hit_points)
	_check(CombatLoot.ninth_life_used(archer.armor) and not CombatLoot.ninth_life_used(armor),
		"같은 아이템의 두 인스턴스는 각각 한 번 작동한다.")
	actions._damage(archer, archer.hit_points)
	warrior.hit_points = 1
	actions.dice = ScriptedDice.new([4], [4])
	actions._on_turn_started(warrior)
	var dice_problems: Array[String] = ScriptedDice.finish()
	_check(dice_problems.is_empty(), "화상 틱 뒤 독 주사위를 굴리지 않는다: %s" % [dice_problems])
	_check(warrior.hit_points == ceili(base_hp / 2.0) and not actions.is_over(),
		"마지막 아군도 패배보다 먼저 최대 HP의 절반으로 부활한다.")
	_check(warrior.status_effects.is_empty() and not warrior.is_stunned and not warrior.fallen,
		"부활은 화상과 독을 제거한다.")
	_check(loot.describe(warrior.armor).contains("사용됨") and not loot.icon_path(armor).is_empty()
		and not logs.filter(func(line: String) -> bool: return "부활" in line).is_empty(),
		"사용됨 설명과 임시 아이콘, 부활 로그가 있다.")
	var saved: Dictionary = {"combat": battle.combat_state()}
	_check(GameSave.write(1, 1, saved) == OK, "전투 상태를 파일에 저장한다.")
	_check(battle.restore_save(GameSave.read().get("sections", {})) and CombatLoot.ninth_life_used(warrior.armor),
		"저장한 전투 복원 뒤에도 사용됨이 남는다.")
	battle._give_up()
	battle._restart()
	_check(CombatLoot.ninth_life_used(warrior.armor) and warrior.hit_points > 0,
		"전투 포기 후 막을 다시 시작해도 사용됨이 남는다.")
	actions._damage(warrior, warrior.hit_points)
	_check(warrior.hit_points == 0, "사용됨 방어구는 다시 부활시키지 않는다.")
	archer.armor = loot.make_item(name)
	_check(loot.unequip_armor(warrior) and CombatLoot.ninth_life_used(loot.bag.back()),
		"사용됨 방어구를 가방에 보관할 수 있다.")
	var drops: Array[Dictionary] = []
	battle.preparation.state.open(loot, battle.party, drops, false, false, true)
	_check(battle.preparation.state.discard_bag_item(loot.bag.size() - 1),
		"사용됨 방어구를 가방에서 버릴 수 있다.")
	var pit: Vector2i = archer.cell + Vector2i(1, 0)
	actions.grid.pits.append(pit)
	actions._land(archer, pit)
	_check(archer.hit_points == 0 and not CombatLoot.ninth_life_used(archer.armor),
		"낭떠러지 낙사는 부활을 쓰지 않는다.")
	GameSave.delete()
	DirAccess.remove_absolute(directory)
	battle.queue_free()
	await process_frame
	print("Combat unique shared: %d failures" % failures)
	quit(0 if failures == 0 else 1)
