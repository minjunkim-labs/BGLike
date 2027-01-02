extends "res://tests/combat_hud_base.gd"
## 이동·공격·반응 연출과 발밑 표시가 실제로 진행되고 끝나는지 검사한다.


func _run_tests() -> void:
	await _open_played_battle()
	_dress_archer()
	await _test_bow_bash_swing()
	await _test_warrior_swing()
	await _test_barbarian_swing()
	await _test_reaction_flow()
	await _test_reaction_focus()
	_test_presentation_speed()
	_test_idle_offbeat()
	await _test_presentation_move_time()
	await _test_turn_tile_battle()
	await _test_turn_tile_steps()
	await _test_action_animations()
	var previous_fps: int = Engine.max_fps
	var previous_scale: float = Engine.time_scale
	# 긴 프레임에서는 짧은 Tween이 프레임 관찰 사이에 끝날 수 있다.
	Engine.max_fps = 5
	Engine.time_scale = 3.0
	await _test_action_animations()
	Engine.max_fps = previous_fps
	Engine.time_scale = previous_scale
	await _test_rock_presentation()
	await _test_rock_pushes_two_cells()
	await _test_pulled_into_pit_after_the_roll()
	await _test_glide_ignores_later_rolls()
	await _test_hit_ignores_queued_rolls()
	await _test_resist_after_the_touch()
	await _test_breathing()
	_test_arrow_speed()
	await _test_firework_bursts_on_landing()
	await _test_draw_interrupted()
	await _close_battle()
	await _test_mother_spider_swing()
	await _test_ranged_release()


## 활 후려치기는 화살을 쏘지 않고 활을 휘두르는 그림을 쓴다. 굴림 없이 칸을 쏘는 공격은 공격 그림으로 화살을 쏜다.
func _test_bow_bash_swing() -> void:
	_reset_units()
	var archer: CombatUnit = null
	for unit: CombatUnit in units:
		if unit.is_ally and unit.kind == CombatUnit.Kind.ARCHER:
			archer = unit
	var target: CombatUnit = units[2]
	for index: int in range(units.size()):
		units[index].cell = Vector2i(index, 0)
	archer.cell = Vector2i(5, 5)
	target.cell = Vector2i(6, 5)
	turns.select_unit(archer)
	battle.call("_update_turn_ui")
	for bash: bool in [true, false]:
		var seen: Dictionary = _watch_arrow(target)
		var states: Array[String] = []
		var watch: Callable = func() -> void:
			states.append(String((archer.get("_sprite") as AnimatedSprite2D).animation).get_slice("_", 0))
		process_frame.connect(watch)
		if bash:
			await actions.bash_animation.call(archer, target)
			await process_frame
		else:
			await actions.cell_attack_animation.call(archer, target.cell)
		process_frame.disconnect(watch)
		battle.child_entered_tree.disconnect(seen["_callable"])
		_check(seen.has("origin") != bash and ("bash" in states) == bash,
			"%s: 화살 %s, 자세 %s" % ["활 후려치기" if bash else "칸 쏘기", seen.has("origin"), states])
	_reset_units()
	battle.call("_update_turn_ui")


## 전사는 주사위가 구르는 동안 칼을 치켜들었다가, 칼이 닿는 그림이 나오는 순간에 피해를 준다. 굴림이 없는 반격과 상자는 멈추지 않는다.
func _test_warrior_swing() -> void:
	_reset_units()
	actions.grid.props.clear()
	var warrior: CombatUnit = units[0]
	var target: CombatUnit = units[2]
	var sprite: AnimatedSprite2D = warrior.get_node("Sprite")
	var frames: SpriteFrames = sprite.sprite_frames
	_check(frames.get_frame_count("attack_right") == 6 and frames.get_frame_count("attack_left") == 6, "전사 공격은 좌우 6장")
	for unit: CombatUnit in units:
		var drawn: bool = unit.is_ally or unit.get_art_id() in ["novice_barbarian", "mother_spider"]
		_check((unit.get_node("Sprite") as AnimatedSprite2D).sprite_frames.get_frame_count("attack_right") == (6 if drawn else 2)
			and unit.has_swing() == drawn, "전사·궁수·풋내기 야만인·엄마 거미의 공격만 6장이고 다른 적은 그대로 2장: %s" % unit.get_display_name())
	var seconds: float = 0.0
	for frame: int in range(6):
		seconds += frames.get_frame_duration("attack_right", frame) / frames.get_animation_speed("attack_right")
	_check(absf(seconds - 0.736) < 0.001, "전사 공격 전체 길이 0.74초: %s" % seconds)
	var strikes: Array[Array] = []
	var on_struck: Callable = func(_attacker: CombatUnit, _target: CombatUnit, _cell: Vector2i, hit: bool) -> void:
		strikes.append([String(sprite.animation), sprite.frame, hit])
	actions.struck.connect(on_struck)
	var sweeps: Array[int] = []
	var on_effect: Callable = func(node: Node) -> void:
		var effect: AnimatedSprite2D = node as AnimatedSprite2D
		if effect != null and "/sweep_" in effect.sprite_frames.get_frame_texture(&"play", 0).resource_path and strikes.is_empty():
			sweeps.append(sprite.frame if sprite.animation == &"attack_right" else -1)
	var on_reaction: Callable = func(_kind: String, _prompt: String) -> void:
		hud.reaction_dialog.get_ok_button().pressed.emit()
	actions.reaction_requested.connect(on_reaction)
	for case: String in ["attack", "miss", "cross_slash", "sweep", "background", "counter", "crate", "move_away", "abort", "over", "sweep_over"]:
		_reset_units()
		for index: int in range(units.size()):
			units[index].cell = Vector2i(index, 0)
		warrior.cell = Vector2i(5, 5)
		# 화면 왼쪽 위의 대상이라 왼쪽을 보고 휘두른다. 휩쓸기는 오른쪽을 본다.
		target.cell = Vector2i(6, 5) if case == "sweep" else Vector2i(4, 5)
		target.hit_points = 1000
		target.reaction_left = 0
		if case == "sweep":
			units[3].cell = Vector2i(5, 4)
			units[3].hit_points = 1000
		turns.select_unit(warrior)
		battle.call("_update_turn_ui")
		strikes.clear()
		# 명중굴림은 가장 큰 눈(맞음)이나 1(빗나감)이다. 대상이 둘이거나 두 번 베면 피해만 한 번 더 굴린다. 기회 공격은 건강으로 굴린다.
		var rolls: Array[int] = [ScriptedDice.attack_sides(warrior)[0], 3]
		if case == "miss":
			rolls = [1]
		elif case in ["cross_slash", "sweep"]:
			rolls.append(3)
		elif case == "move_away":
			rolls = [ScriptedDice.attack_sides(warrior, 1, "opportunity")[0], 3]
		elif case in ["counter", "crate"]:
			rolls = [3]
		elif case in ["abort", "over", "sweep_over"]:
			rolls = []
		var scripted: ScriptedDice = ScriptedDice.new(rolls)
		# 이긴 전투와 부서진 상자는 전리품을 굴린다. 이 검사가 볼 값이 아니다.
		actions.dice = scripted.then_seeded() if case in ["sweep_over", "crate"] else scripted
		# 굴림이 도는 동안의 자세와 그때까지의 타격 수.
		var waiting: Array[int] = []
		var watch: Callable = func() -> void:
			if battle.dice_view.is_waiting() and strikes.is_empty() and sprite.animation.begins_with("attack") and not sprite.is_playing():
				waiting.append(sprite.frame)
		process_frame.connect(watch)
		var side: String = "attack_right" if case == "sweep" else "attack_left"
		var other_result: CombatChecks.RollResult = CombatChecks.RollResult.new()
		other_result.rolls = [6]
		other_result.faces = [2]
		other_result.selected_roll = 6
		other_result.total = 6
		var other_roll: CombatDiceRoll = CombatDiceRoll.save(warrior, 20, other_result, 0, "DC", 9)
		match case:
			"attack", "miss":
				await actions.attack(warrior, target)
				_check(strikes == [[side, warrior.swing_strike_frame(), case == "attack"]], "%s: 칼이 닿는 그림에서 판정: %s" % [case, strikes])
			"cross_slash":
				await actions.cross_slash(warrior, target)
				_check(strikes == [[side, warrior.swing_strike_frame(), true], [side, warrior.swing_strike_frame(), true]],
					"십자 베기는 두 번 모두 칼이 닿는 그림에서 판정: %s" % [strikes])
			"sweep":
				var effects: Node = battle.get("presentation").get("_hit_effects")
				effects.child_entered_tree.connect(on_effect)
				await actions.sweep(warrior, target.cell)
				effects.child_entered_tree.disconnect(on_effect)
				_check(strikes.size() == 2 and not sweeps.is_empty()
					and sweeps.all(func(frame: int) -> bool: return frame == warrior.swing_strike_frame()),
					"휩쓸기의 베기 효과는 처음 내려칠 때 보인다: %s %s" % [strikes, sweeps])
			"background":
				# 먼저 시작한 배경 굴림이 끝나도 자기 명중굴림을 마저 기다린다.
				actions.resolution.show_roll_in_background(other_roll)
				await actions.attack(warrior, target)
				_check(strikes == [[side, warrior.swing_strike_frame(), true]], "배경 굴림이 아니라 명중굴림이 끝난 뒤 내려친다: %s" % [strikes])
			"counter":
				await actions.call("_counter", warrior, target)
				_check(strikes == [[side, warrior.swing_strike_frame(), true]], "반격은 굴림을 기다리지 않고 칼이 닿는 그림에서 맞는다: %s" % [strikes])
			"crate":
				target.cell = Vector2i(0, 9)
				var touched: Array[int] = []
				var on_touch: Callable = func(_cell: Vector2i, _broken: bool) -> void: touched.append(sprite.frame)
				actions.prop_impacted.connect(on_touch)
				await actions.attack_prop(warrior, actions.create_prop(Vector2i(4, 5), "crate"))
				actions.prop_impacted.disconnect(on_touch)
				_check(touched == [warrior.swing_strike_frame()], "상자는 멈추지 않고 휘둘러 칼이 닿는 그림에서 맞는다: %s" % [touched])
				actions.grid.props.clear()
			"move_away":
				await actions.attack(warrior, target)
				actions.move_to(warrior, Vector2i(6, 5))
				_check(sprite.animation == &"move_right", "칼을 거두는 중에 움직이면 바로 걷는다: %s" % sprite.animation)
				while actions.busy:
					await process_frame
			"over":
				await actions.attack_animation.call(warrior, target)
				for unit: CombatUnit in units:
					if not unit.is_ally:
						unit.hit_points = 0
				await actions.roll_animation.call(other_roll)
				_check(actions.is_over() and sprite.animation == &"idle_left", "전투가 끝났으면 내려치지 않고 자세를 푼다")
			"sweep_over":
				# 칼을 치켜드는 동안 전투가 끝난다. 굴리지 않고 끝나므로 베기 효과도 나지 않는다.
				var over_effects: Node = battle.get("presentation").get("_hit_effects")
				sweeps.clear()
				over_effects.child_entered_tree.connect(on_effect)
				actions.sweep(warrior, target.cell)
				for unit: CombatUnit in units:
					if not unit.is_ally:
						unit.hit_points = 0
				while actions.busy:
					await process_frame
				over_effects.child_entered_tree.disconnect(on_effect)
				_check(strikes.is_empty() and sweeps.is_empty() and sprite.animation.begins_with("idle"),
					"치켜드는 중에 끝난 휩쓸기는 효과 없이 자세를 푼다: %s" % [sweeps])
			"abort":
				await actions.attack_animation.call(warrior, target)
				_check(sprite.frame == CombatPresentation.CHARGE_FRAMES[0][0] and not sprite.is_playing(), "자세를 잡기를 기다리지 않고 굴림으로 넘어간다: %d" % sprite.frame)
				await create_timer(CombatDiceRollView.TUMBLE_TIME + 0.05).timeout
				_check(sprite.frame == CombatUnit.SWING_RAISED_FRAME and not sprite.is_playing(), "굴림 전에는 칼을 치켜들고 멈춘다")
				actions.changed.emit()
				_check(sprite.animation == &"idle_left", "굴림 없이 끝난 동작은 치켜든 자세를 푼다")
		process_frame.disconnect(watch)
		if case in ["attack", "miss", "cross_slash", "sweep"]:
			_check(_charges(waiting), "%s: 굴림이 도는 동안 칼을 차례로 치켜든다: %s" % [case, waiting])
		await create_timer(CombatPresentation.duration(warrior.swing_time_left()) + 0.1).timeout
		_check(sprite.animation.begins_with("idle") and warrior.swing_time_left() == 0.0, "%s: 휘두른 뒤 대기로 돌아온다" % case)
	actions.struck.disconnect(on_struck)
	actions.reaction_requested.disconnect(on_reaction)
	_reset_units()
	battle.call("_update_turn_ui")


## 풋내기 야만인은 도끼를 치켜들었다가 대상 쪽으로 나가며 내려치고, 도끼가 닿는 그림에서 판정한다. 닿는 때는 두 장짜리 적과 같다.
func _test_barbarian_swing() -> void:
	_reset_units()
	actions.grid.props.clear()
	var target: CombatUnit = units[0]
	var barbarian: CombatUnit = units[units.find_custom(func(unit: CombatUnit) -> bool: return unit.get_art_id() == "novice_barbarian")]
	var sprite: AnimatedSprite2D = barbarian.get_node("Sprite")
	_check(is_equal_approx(barbarian.swing_time(0, barbarian.swing_strike_frame()),
		CombatPresentation.WINDUP_TIME + CombatPresentation.STRIKE_TIME), "두 장짜리 적과 같은 때에 닿는다")
	var strikes: Array[Array] = []
	var on_struck: Callable = func(_attacker: CombatUnit, _target: CombatUnit, _cell: Vector2i, hit: bool) -> void:
		strikes.append([String(sprite.animation), sprite.frame, hit, barbarian.pose_offset.x])
	actions.struck.connect(on_struck)
	var seen: Array[int] = []
	var watch: Callable = func() -> void:
		if sprite.animation.begins_with("attack") and (seen.is_empty() or seen[-1] != sprite.frame):
			seen.append(sprite.frame)
	process_frame.connect(watch)
	for case: String in ["right", "left", "miss"]:
		_reset_units()
		for index: int in range(units.size()):
			units[index].cell = Vector2i(index, 0)
		barbarian.cell = Vector2i(5, 5)
		target.cell = Vector2i(6, 5) if case == "right" else Vector2i(4, 5)
		target.hit_points = 1000
		while turns.current_unit != barbarian:
			turns.end_turn()
		# 빗나가면 전사의 반격 창이 뜨므로 제 턴에 돌려받은 반응을 비운다.
		target.reaction_left = 0
		battle.call("_update_turn_ui")
		strikes.clear()
		seen.clear()
		var rolls: Array[int] = [1]
		if case != "miss":
			rolls = [ScriptedDice.attack_sides(barbarian)[0], 3]
		actions.dice = ScriptedDice.new(rolls)
		await actions.attack(barbarian, target)
		var side: float = 1.0 if case == "right" else -1.0
		_check(strikes.size() == 1 and strikes[0].slice(0, 3) == ["attack_right" if case == "right" else "attack_left", barbarian.swing_strike_frame(), case != "miss"]
			and float(strikes[0][3]) * side > 2.0, "%s: 대상 쪽으로 나간 채 도끼가 닿는 그림에서 판정: %s" % [case, strikes])
		await create_timer(CombatPresentation.duration(barbarian.swing_time_left() + CombatPresentation.RETURN_TIME) + 0.15).timeout
		_check(seen == [0, 1, 2, 3, 4, 5], "%s: 여섯 장을 차례로 보인다: %s" % [case, seen])
		_check(sprite.animation.begins_with("idle") and barbarian.pose_offset == Vector2.ZERO, "%s: 휘두른 뒤 제자리에서 대기로 돌아온다" % case)
	process_frame.disconnect(watch)
	actions.struck.disconnect(on_struck)
	_reset_units()
	battle.call("_update_turn_ui")


## 엄마 거미는 앞다리를 치켜들었다가 내리꽂는 그림에서 판정한다. 새끼를 낳을 때는 찌르지 않고 몸만 낮췄다가 돌아온다.
func _test_mother_spider_swing() -> void:
	battle = (load("res://scenes/combat/battle.tscn") as PackedScene).instantiate() as Node2D
	battle.set("party_kinds", [CombatUnit.Kind.WARRIOR, CombatUnit.Kind.ARCHER] as Array[CombatUnit.Kind])
	battle.set("start_stage", 3)
	root.add_child(battle)
	battle.set_process(false)
	battle.call("start_battle")
	await process_frame
	units = battle.get("units")
	turns = battle.get("turns") as CombatTurns
	actions = battle.get("actions") as CombatActions
	var mother: CombatUnit = units[units.find_custom(func(unit: CombatUnit) -> bool: return unit.get_art_id() == "mother_spider")]
	var target: CombatUnit = units[0]
	ScriptedDice.arrange_turns(turns, units, [mother, target] as Array[CombatUnit])
	mother.cell = Vector2i(8, 9)
	target.cell = Vector2i(7, 9)
	target.hit_points = 1000
	target.reaction_left = 0
	var sprite: AnimatedSprite2D = mother.get_node("Sprite")
	_check(is_equal_approx(mother.swing_time(0, mother.swing_strike_frame()),
		CombatPresentation.WINDUP_TIME + CombatPresentation.STRIKE_TIME), "두 장짜리 적과 같은 때에 닿는다")
	var strikes: Array[Array] = []
	actions.struck.connect(func(_attacker: CombatUnit, _target: CombatUnit, _cell: Vector2i, hit: bool) -> void:
		strikes.append([String(sprite.animation), sprite.frame, hit]))
	var seen: Array[int] = []
	var watch: Callable = func() -> void:
		if sprite.animation.begins_with("attack") and (seen.is_empty() or seen[-1] != sprite.frame):
			seen.append(sprite.frame)
	# 장면을 막 연 긴 프레임이 짧은 첫 장을 건너뛰지 않게 한다.
	await create_timer(0.2).timeout
	process_frame.connect(watch)
	actions.dice = ScriptedDice.new([ScriptedDice.attack_sides(mother)[0], 3] as Array[int])
	await actions.attack(mother, target)
	_check(strikes == [["attack_left", mother.swing_strike_frame(), true]] and mother.pose_offset.x < -2.0, "엄마 거미는 나간 채 앞다리가 닿는 그림에서 판정: %s" % [strikes])
	await create_timer(CombatPresentation.duration(mother.swing_time_left() + CombatPresentation.RETURN_TIME) + 0.15).timeout
	_check(seen == [0, 1, 2, 3, 4, 5] and sprite.animation.begins_with("idle") and mother.pose_offset == Vector2.ZERO, "엄마 거미는 여섯 장을 보이고 제자리로 돌아온다: %s" % [seen])
	seen.clear()
	mother.action_left = 1
	actions.dice = ScriptedDice.new([]).then_seeded()
	_check(actions.spawn_spiderling(mother), "새끼를 낳는다")
	await create_timer(CombatPresentation.duration(CombatPresentation.WINDUP_TIME + CombatPresentation.STRIKE_HOLD_TIME) + 0.15).timeout
	_check(seen == [0] and sprite.animation.begins_with("idle"), "새끼를 낳을 때는 몸을 낮춘 첫 장만 보인다: %s" % [seen])
	process_frame.disconnect(watch)
	(battle.get("sounds") as CombatSounds).stop_all()
	battle.queue_free()
	await process_frame


## 궁수와 마법사는 주사위가 구르는 동안 시위를 당기거나 지팡이를 치켜든다. 굴림이 끝나 화살·쐐기돌이 떠나는 그림이 나오는 순간에
## 그림 속 그 자리에서 투사체가 날아가고, 닿을 때 피해가 난다. 상자와 빈 칸은 굴림이 없어 멈추지 않는다.
func _test_ranged_release() -> void:
	battle = (load("res://scenes/combat/battle.tscn") as PackedScene).instantiate() as Node2D
	battle.set("party_kinds", [CombatUnit.Kind.ARCHER, CombatUnit.Kind.MAGE] as Array[CombatUnit.Kind])
	root.add_child(battle)
	battle.set_process(false)
	battle.call("start_battle")
	await process_frame
	units = battle.get("units")
	turns = battle.get("turns") as CombatTurns
	actions = battle.get("actions") as CombatActions
	actions.initialize(units, turns)
	hud = battle.get_node("UI/TurnHud") as CombatTurnHud
	var effects: Node = battle.get("presentation").get("_hit_effects")
	var target: CombatUnit = units[2]
	for actor: CombatUnit in units.slice(0, 2):
		var archer: bool = actor.kind == CombatUnit.Kind.ARCHER
		var action: String = "attack" if archer else "keystone"
		# 오른쪽을 볼 때 그림에서 투사체가 떠나는 자리(칸 표면 기준 논리 px). 궁수는 화살의 가운데, 마법사는 지팡이 위의 쐐기돌이다.
		var point: Vector2 = Vector2(8.5, -11.5) if archer else Vector2(13, -20)
		var sprite: AnimatedSprite2D = actor.get_node("Sprite")
		_check(sprite.sprite_frames.get_frame_count("attack_right") == 6 and sprite.sprite_frames.get_frame_count("attack_left") == 6,
			"궁수·마법사 공격은 좌우 6장: %s" % actor.get_display_name())
		# [방향, 장, 떠난 자리, 떠날 때 대상 HP]와 판정이 난 순간 남아 있던 투사체 수.
		var shots: Array[Array] = []
		var flying: Array[Node] = []
		var strikes: Array[Array] = []
		var on_shot: Callable = func(node: Node) -> void:
			var lob: AnimatedSprite2D = node as AnimatedSprite2D
			if node.name == &"Arrow" or lob != null and "/keystone/" in lob.sprite_frames.get_frame_texture(&"play", 0).resource_path:
				shots.append([String(sprite.animation), sprite.frame, (node as Node2D).position - actor.position - Vector2(0, actor.floor_offset_y), target.hit_points])
				flying.append(node)
		var on_struck: Callable = func(_attacker: CombatUnit, _target: CombatUnit, _cell: Vector2i, hit: bool) -> void:
			strikes.append([hit, flying.filter(func(node: Variant) -> bool: return is_instance_valid(node) and not (node as Node).is_queued_for_deletion()).size()])
		battle.child_entered_tree.connect(on_shot)
		effects.child_entered_tree.connect(on_shot)
		actions.struck.connect(on_struck)
		var cases: Array[String] = ["right", "left", "miss", "crate", "abort"]
		if archer:
			cases.append_array(["empty_cell", "barrage", "bash_after"])
		cases.append("over")
		for case: String in cases:
			for index: int in range(units.size()):
				units[index].cell = Vector2i(index, 0)
				units[index].hit_points = units[index].get_max_hit_points()
				units[index].clear_unit_effects()
				CombatActionRules.restore_combat_uses(units[index])
			actions.grid.props.clear()
			actions.grid.water_cells.clear()
			actor.cell = Vector2i(5, 5)
			var to_left: bool = case != "right"
			target.cell = Vector2i(3, 5) if to_left else Vector2i(7, 5)
			if case == "bash_after":
				target.cell = Vector2i(4, 5)
			target.hit_points = 1000
			target.reaction_left = 0
			ScriptedDice.arrange_turns(turns, units, [actor])
			battle.call("_update_turn_ui")
			shots.clear()
			flying.clear()
			strikes.clear()
			var best: int = ScriptedDice.attack_sides(actor)[0]
			var rolls: Array[int] = [best, 3]
			match case:
				"miss":
					rolls = [1]
				"crate":
					rolls = [3]
				"abort", "over", "bash_after":
					rolls = []
				"empty_cell":
					rolls = [1]
				"barrage":
					actor.aegisal_left = 2
					actor.weapon = actions.loot.make_item("oji_bow", {"attack_bonus": 0, "damage_bonus": 0, "barrage_cap": 2})
					rolls = [best, 3, 3, best, 3, 3]
			actions.dice = ScriptedDice.new(rolls).then_seeded() if case == "crate" else ScriptedDice.new(rolls)
			var waiting: Array[Array] = []
			var watch: Callable = func() -> void:
				if battle.dice_view.is_waiting() and strikes.is_empty() and not sprite.is_playing():
					waiting.append([String(sprite.animation), sprite.frame])
			process_frame.connect(watch)
			var side: String = "attack_left" if to_left else "attack_right"
			var shot: Array = [side, 2 if archer else 3, point * Vector2(-1, 1) if to_left else point, 1000]
			var place: String = "%s %s" % [actor.get_display_name(), case]
			match case:
				"right", "left", "miss":
					if archer:
						await actions.attack(actor, target)
					else:
						await actions.keystone(actor, target.cell)
					_check(shots == [shot], "%s: 떠나는 그림이 나오는 순간 그림 속 자리에서 한 번 날아간다: %s" % [place, shots])
					_check(strikes == [[case != "miss", 0]], "%s: 투사체가 닿은 뒤에 판정이 난다: %s" % [place, strikes])
					_check(waiting.all(func(seen: Array) -> bool: return seen[0] == side)
						and _charges(waiting.map(func(seen: Array) -> int: return seen[1])), "%s: 굴림이 도는 동안 차례로 당긴다: %s" % [place, waiting])
				"crate":
					target.cell = Vector2i(0, 9)
					var crate: CombatGrid.Prop = actions.create_prop(Vector2i(3, 5), "crate")
					if archer:
						await actions.attack_prop(actor, crate)
					else:
						await actions.keystone(actor, crate.cell)
					_check(shots == [shot] and waiting.is_empty() and strikes == [[true, 0]], "%s: 굴림 없이 바로 쏜다: %s %s" % [place, shots, strikes])
				"empty_cell":
					target.cell = Vector2i(0, 9)
					await actions.trick_arrow(actor, Vector2i(3, 5))
					_check(shots == [shot] and waiting.is_empty(), "%s: 굴림 없이 바로 쏜다: %s" % [place, shots])
				"barrage":
					await actions.arrow_barrage(actor, target)
					_check(shots.size() == 2 and shots.all(func(seen: Array) -> bool: return seen.slice(0, 3) == shot.slice(0, 3))
						and strikes == [[true, 0], [true, 0]], "%s: 발마다 다시 당겨 쏜다: %s %s" % [place, shots, strikes])
					actor.weapon = {}
				"bash_after":
					# 쏜 자세를 거두는 중에 이어서 후려쳐도 활 후려치기 그림으로 바뀌고, 남은 시간은 세지 않는다.
					actor.play_attack()
					await actions.bash_animation.call(actor, target)
					_check(sprite.animation == &"bash_left" and sprite.frame == CombatUnit.SIMPLE_RAISED_FRAME and not sprite.is_playing()
						and actor.swing_time_left() == 0.0, "%s: 활을 치켜들고 굴림을 기다린다" % place)
					var roll: CombatChecks.RollResult = CombatChecks.RollResult.new()
					roll.rolls = [6]
					roll.faces = [2]
					roll.selected_roll = 6
					roll.total = 6
					await actions.roll_animation.call(CombatDiceRoll.hit(actor, 6, roll, 0, 4))
					_check(shots.is_empty() and sprite.frame == CombatUnit.SIMPLE_STRIKE_FRAME and actor.pose_offset.x < -3.0,
						"%s: 굴림이 끝나면 쏘지 않고 대상 쪽으로 나가며 휘두른다: %s %s" % [place, shots, actor.pose_offset])
				"abort":
					await actions.attack_animation.call(actor, target)
					await create_timer(CombatDiceRollView.TUMBLE_TIME + 0.05).timeout
					_check(sprite.frame == CombatUnit.SWING_RAISED_FRAME and not sprite.is_playing() and shots.is_empty(), "%s: 굴림 전에는 쏘지 않는다" % place)
					actions.changed.emit()
					_check(sprite.animation == &"idle_left", "%s: 굴림 없이 끝난 동작은 자세를 푼다" % place)
				"over":
					await actions.attack_animation.call(actor, target)
					for unit: CombatUnit in units:
						if not unit.is_ally:
							unit.hit_points = 0
					var result: CombatChecks.RollResult = CombatChecks.RollResult.new()
					result.rolls = [6]
					result.faces = [2]
					result.selected_roll = 6
					result.total = 6
					await actions.roll_animation.call(CombatDiceRoll.save(actor, 20, result, 0, "DC", 9))
					_check(actions.is_over() and shots.is_empty() and sprite.animation == &"idle_left", "%s: 전투가 끝났으면 쏘지 않고 자세를 푼다" % place)
			process_frame.disconnect(watch)
			await create_timer(CombatPresentation.duration(actor.swing_time_left() + CombatPresentation.STRIKE_HOLD_TIME + CombatPresentation.RETURN_TIME) + 0.15).timeout
			_check(sprite.animation.begins_with("idle") and actor.swing_time_left() == 0.0, "%s: 쏜 뒤 대기로 돌아온다: %s" % [place, sprite.animation])
		battle.child_entered_tree.disconnect(on_shot)
		effects.child_entered_tree.disconnect(on_shot)
		actions.struck.disconnect(on_struck)
	await _test_shot_paths(units[0], target)
	(battle.get("sounds") as CombatSounds).stop_all()
	battle.queue_free()
	await process_frame


## 바람 활의 기본 공격만 엄폐를 넘는 곡선이고, 그 활로 쏘는 스킬은 곧게 난다.
## 적 궁수가 노리는 아군은 시위를 당길 때부터 화살이 닿을 때까지 발밑 칸과 붉은 화살표로 짚는다.
func _test_shot_paths(archer: CombatUnit, target: CombatUnit) -> void:
	var presentation: CombatPresentation = battle.get("presentation") as CombatPresentation
	var enemy_kind: CombatUnit.Kind = target.kind
	for case: String in ["wind", "wind_trick", "enemy"]:
		for index: int in range(units.size()):
			units[index].cell = Vector2i(index, 0)
			units[index].hit_points = 1000
			units[index].clear_unit_effects()
			CombatActionRules.restore_combat_uses(units[index])
		archer.cell = Vector2i(5, 5)
		target.cell = Vector2i(8, 5)
		target.reaction_left = 0
		archer.reaction_left = 0
		archer.reflex_left = 0
		archer.weapon = actions.loot.make_item("wind_bow", {"attack_bonus": 0, "damage_bonus": 0}) if case != "enemy" else {}
		target.kind = CombatUnit.Kind.ARCHER if case == "enemy" else enemy_kind
		var actor: CombatUnit = target if case == "enemy" else archer
		ScriptedDice.arrange_turns(turns, units, [actor])
		battle.call("_update_turn_ui")
		var best: int = ScriptedDice.attack_sides(actor)[0]
		var rolls: Array[int] = [best, 3]
		if case == "wind_trick":
			rolls = [1]
		actions.dice = ScriptedDice.new(rolls).then_seeded()
		# [화살이 직선에서 솟은 높이의 최댓값, 날아가기 전에 본 표시, 날아가는 동안의 표시]
		var seen: Array = [0.0, false, false]
		var watch: Callable = func() -> void:
			var shot: CombatAimView = presentation.get("_enemy_shot") as CombatAimView
			var beam: bool = (shot != null and shot.visible and not shot.blocked and absf(shot.mark.x - archer.position.x) < 1.0
				and (battle.map.get("_enemy_aim_marks") as Array).size() == 1)
			var arrow: Node2D = battle.get_node_or_null("Arrow") as Node2D
			if arrow == null:
				seen[1] = seen[1] or beam
				return
			seen[2] = seen[2] or beam
			var origin: Vector2 = arrow.get_meta("origin")
			var goal: Vector2 = CombatPresentation.body_of(archer if case == "enemy" else target)
			var along: float = inverse_lerp(origin.x, goal.x, arrow.position.x)
			seen[0] = maxf(seen[0], lerpf(origin.y, goal.y, along) - arrow.position.y)
		process_frame.connect(watch)
		if case == "wind_trick":
			await actions.trick_arrow(actor, target.cell)
		else:
			await actions.attack(actor, archer if case == "enemy" else target)
		process_frame.disconnect(watch)
		if case == "wind":
			_check(seen[0] > CombatHitEffects.LOB_HEIGHT * 0.5 and seen[0] <= CombatHitEffects.LOB_HEIGHT + 0.5, "바람 활의 화살은 엄폐를 넘는 곡선으로 난다: %s" % [seen])
		else:
			_check(seen[0] < 1.0, "%s: 화살은 곧게 난다: %s" % [case, seen])
		_check(seen[1] == (case == "enemy") and seen[2] == (case == "enemy"), "%s: 적 궁수가 노리는 아군만 쏘기 전부터 닿을 때까지 짚는다: %s" % [case, seen])
		_check((battle.map.get("_enemy_aim_marks") as Array).is_empty(), "%s: 쏘고 나면 표시가 없음" % case)
		await create_timer(CombatPresentation.duration(actor.swing_time_left() + CombatPresentation.STRIKE_HOLD_TIME + CombatPresentation.RETURN_TIME) + 0.15).timeout
	archer.weapon = {}
	await _test_enemy_shot_ends(presentation, archer, target)
	target.kind = enemy_kind


## 적 궁수가 바위벽을 쏘면 그 칸을 짚고, 쏘는 도중에 전투를 포기하면 짚은 표시가 그 자리에서 사라진다. 적 궁수로 바뀐 target을 받는다.
func _test_enemy_shot_ends(presentation: CombatPresentation, archer: CombatUnit, target: CombatUnit) -> void:
	var marks: Callable = func() -> int: return (battle.map.get("_enemy_aim_marks") as Array).size()
	ScriptedDice.arrange_turns(turns, units, [target])
	var wall: CombatGrid.Prop = actions.create_prop(Vector2i(7, 6), "rock_wall")
	var seen: Array[int] = [0]
	var watch: Callable = func() -> void: seen[0] = maxi(seen[0], marks.call())
	process_frame.connect(watch)
	await presentation.animate_prop(target, wall, null)
	process_frame.disconnect(watch)
	_check(seen[0] == 1 and marks.call() == 0, "적 궁수가 쏘는 바위벽의 칸을 닿을 때까지 짚음: %s, 남은 표시 %d" % [seen, marks.call()])
	target.action_left = 1
	actions.attack(target, archer)
	var frames: int = 0
	while marks.call() == 0 and frames < 300:
		frames += 1
		await process_frame
	_check(marks.call() == 1, "적이 쏘기 전에 노리는 아군을 짚음")
	actions.give_up()
	_check(marks.call() == 0 and not (presentation.get("_enemy_shot") as CombatAimView).visible, "포기하면 바로 표시를 거둠")
	while actions.busy:
		await process_frame
	_check(marks.call() == 0, "포기한 뒤에 표시가 다시 생기지 않음")


func _test_action_animations() -> void:
	_reset_units()
	units[0].cell = Vector2i(4, 4)
	units[1].cell = Vector2i(0, 0)
	units[2].cell = Vector2i(8, 8)
	units[3].cell = Vector2i(9, 9)
	battle.call("_update_turn_ui")
	var origin: Vector2 = units[0].position
	var finished: Array[bool] = [false]
	_animated_move(units[0], Vector2i(4, 2), finished)
	_check(actions.busy and units[0].is_moving and units[0].cell == Vector2i(4, 4)
		and units[0].movement_left == 3, "이동 연출 시작은 입력 잠금, 논리 칸·이동력 유지")
	hud.end_button.pressed.emit()
	hud.unit_selected.emit(units[1])
	hud.result_button.pressed.emit()
	_check(turns.current_unit == units[0] and battle.progress.stage_index == 0,
		"이동 중 턴 종료·유닛 전환·스테이지 전환 거부")
	await process_frame
	await process_frame
	await process_frame
	var intermediate: Vector2 = units[0].position
	battle.call("_update_turn_ui")
	_check(units[0].position == intermediate and units[0].position != origin,
		"이동 중 UI 갱신은 실제 중간 위치를 되돌리지 않음")
	while not finished[0]:
		await process_frame
	_check(units[0].cell == Vector2i(4, 2) and units[0].movement_left == 1
		and units[0].position == (battle.get_node("Map") as TileMapLayer).map_to_local(units[0].cell)
		and not units[0].is_moving and units[0].body_offset_y == 0.0 and not actions.busy,
		"두 사각 칸 이동은 도착 후 자원 갱신과 몸통·입력 복구")
	for side: bool in [true, false]:
		_reset_units()
		var actor: CombatUnit = units[1] if side else units[3]
		var target: CombatUnit = units[2] if side else units[0]
		actor.cell = Vector2i(1, 4) if side else Vector2i(4, 4)
		target.cell = Vector2i(4, 4) if side else Vector2i(1, 4)
		(units[0] if side else units[2]).cell = Vector2i(9, 9)
		(units[3] if side else units[1]).cell = Vector2i(0, 0)
		target.reaction_left = 0
		if side:
			turns.select_unit(actor)
		else:
			while turns.current_unit != actor:
				turns.end_turn()
		battle.call("_update_turn_ui")
		actions.dice = ScriptedDice.new([20 if side else 10, 2], ScriptedDice.attack_sides(actor) + ScriptedDice.damage_sides(actor))
		var hp: int = target.hit_points
		finished[0] = false
		var seen: Dictionary = _watch_arrow(target)
		_animated_attack(actor, target, finished)
		_check(actions.busy and not battle.has_node("Arrow"),
			"시위를 당긴 첫 공격 프레임에는 날아가는 화살이 아직 없음: %s" % side)
		_check(not actions.can_move(actor, Vector2i(2, 4)) and not actions.can_use(actor, "attack")
			and not await actions.attack(actor, target), "공격 연출 중 중복 입력 거부")
		_check(await _arrow_released(seen, finished) and seen["busy"] and seen["hp"] == hp,
			"아군·적 궁수 기본 공격은 비행 중 피해 적용 전: %s" % side)
		# 두 궁수 모두 공격 그림에서 시위에 건 화살의 자리(아군 64px 그림 (49, 25), 풋내기 왼쪽 그림 (20, 22))에서 쏜다.
		var muzzle: Vector2 = Vector2(8.5, -11.5) if side else Vector2(-6, -13)
		_check(seen.get("origin") == actor.position + Vector2(
			0, actor.floor_offset_y) + muzzle,
			"실제 도트 활의 손잡이 높이 출발점과 좌우를 화살에 적용: %s" % side)
		while not finished[0]:
			await process_frame
		await process_frame
		_check(target.hit_points < hp and actor.action_left == 0
			and not battle.has_node("Arrow")
			and not actions.busy, "화살 도착 후 피해·비용 처리와 투사체 정리")
	_reset_units()
	units[1].cell = Vector2i(1, 4)
	units[2].cell = Vector2i(4, 4)
	turns.select_unit(units[1])
	battle.call("_update_turn_ui")
	actions.dice = _dice_for_miss(units[1])
	finished[0] = false
	var missed_arrow: Dictionary = _watch_arrow(units[2])
	_animated_attack(units[1], units[2], finished)
	_check(await _arrow_released(missed_arrow, finished), "확정 빗나감에도 화살 비행 표시")
	while not finished[0]:
		await process_frame
	_check(units[2].hit_points == units[2].get_max_hit_points() and units[1].action_left == 0,
		"빗나감은 비행 후 행동만 소비하고 피해 없음")
	_reset_units()
	units[0].cell = Vector2i(4, 4)
	units[1].cell = Vector2i(0, 0)
	units[2].cell = Vector2i(9, 9)
	units[3].cell = Vector2i(1, 4)
	while turns.current_unit != units[3]:
		turns.end_turn()
	battle.call("_update_turn_ui")
	actions.dice = ScriptedDice.new([10, 2], ScriptedDice.attack_sides(units[3]) + ScriptedDice.damage_sides(units[3]))
	var reactions: Array[int] = [0]
	var on_reaction: Callable = func(_kind: String, _prompt: String) -> void:
		reactions[0] += 1
		hud.reaction_dialog.get_cancel_button().pressed.emit()
	actions.reaction_requested.connect(on_reaction)
	await actions.attack(units[3], units[0])
	await process_frame
	# 흘려내기를 제거해 맞는 아군 전사에게 묻는 반응이 없다.
	_check(reactions[0] == 0 and units[0].hit_points < units[0].get_max_hit_points()
		and not actions.busy and not hud.reaction_dialog.visible,
		"적 화살 명중은 반응 확인 없이 피해를 주고 전투를 정상 재개")
	actions.reaction_requested.disconnect(on_reaction)
	_reset_units()
	actions.dice = CombatDice.new()
	actions.dice.seed = 100
	for actor: CombatUnit in [units[0], units[1]]:
		_reset_units()
		actions.grid.props.clear()
		actions.floor_loot.clear()
		actor.cell = Vector2i(5, 5)
		(units[1] if actor == units[0] else units[0]).cell = Vector2i(0, 0)
		units[2].cell = Vector2i(8, 8)
		units[3].cell = Vector2i(9, 9)
		turns.select_unit(actor)
		actor.facing_left = false
		var crate: CombatGrid.Prop = actions.create_prop(Vector2i(4, 5), "crate")
		battle.call("_update_turn_ui")
		var event: InputEventMouseButton = InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = true
		event.position = battle.map.get_global_transform_with_canvas() * (
			battle.map.map_to_surface(crate.cell) + Vector2(0, -8))
		var saw_impact: Array[bool] = [false]
		var on_impact: Callable = func(node: Node) -> void:
			if node.name == &"PropAnimation":
				saw_impact[0] = true
				_check(crate.hit_points in range(1, 6) and actor.action_left == 0, "부서지지 않은 상자는 피해가 난 순간부터 흔들린다")
		battle.map.child_entered_tree.connect(on_impact)
		var crate_arrow: Dictionary = _watch_arrow(null)
		battle.call("_unhandled_input", event)
		battle.call("_unhandled_input", event)
		var sprite: AnimatedSprite2D = actor.get_node("Sprite") as AnimatedSprite2D
		_check(actions.busy and actor.facing_left and sprite.animation == &"attack_left"
			and crate.hit_points == 6, "상자 공격은 방향·공격 자세를 먼저 표시하고 입력을 잠근다")
		if actor.kind == CombatUnit.Kind.ARCHER:
			_check(await _arrow_released(crate_arrow, [false]), "궁수의 상자 공격에도 실제 화살이 비행한다")
		else:
			battle.child_entered_tree.disconnect(crate_arrow["_callable"])
		while actions.busy:
			if crate.hit_points == 6:
				battle.call("_unhandled_input", event)
			await process_frame
		_check(saw_impact[0] == (crate.hit_points > 0), "부서지지 않은 상자만 흔들린다: 내구도 %d" % crate.hit_points)
		for _frame: int in range(300):
			if not battle.map.has_node("PropAnimation"):
				break
			await process_frame
		battle.map.child_entered_tree.disconnect(on_impact)
		_check(not battle.map.has_node("PropAnimation"), "물체 피격 연출의 임시 노드를 정리")
		_check(actor.action_left == 0 and crate.hit_points < 6 and not battle.has_node("Arrow"),
			"상자 공격 연출 뒤 기존 피해·행동 비용과 화살 정리를 유지한다")
	actions.grid.props.clear()
	_reset_units()


func _test_rock_presentation() -> void:
	_reset_units()
	actions.grid.props.clear()
	var actor: CombatUnit = units[0]
	actor.cell = Vector2i(5, 5)
	units[1].cell = Vector2i(0, 0)
	units[2].cell = Vector2i(8, 5)
	units[3].cell = Vector2i(9, 9)
	turns.select_unit(actor)
	var rock: CombatGrid.Prop = actions.create_prop(Vector2i(6, 5), "rock")
	var preview: CombatProps.RockRoll = actions.preview_rock(actor, rock)
	var hp: int = units[2].hit_points
	var landing: Vector2i = units[2].cell
	for step: CombatProps.RockStep in preview.steps:
		if step.push and step.target == units[2]:
			landing = step.push_cell
	_check(landing != units[2].cell, "바위 연출 검수는 유닛을 미는 경로를 쓴다")
	battle.call("_update_turn_ui")
	var event: InputEventMouseButton = InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = true
	event.position = battle.map.get_global_transform_with_canvas() * (battle.map.map_to_surface(rock.cell) + Vector2(0, -6))
	# 바위 연출 노드가 사라지는 순간 = 판정 직전. 밀린 유닛은 이미 착지 칸에 그려져 있어야 한다.
	var at_rock_end: Array = []
	var on_rock_end: Callable = func(node: Node) -> void:
		if node.name == &"PropAnimation":
			at_rock_end.append([units[2].position, units[2].cell])
	battle.map.child_exiting_tree.connect(on_rock_end)
	battle.call("_unhandled_input", event)
	battle.call("_unhandled_input", event)
	var seen: bool = false
	var moved_during_roll: bool = false
	while actions.busy:
		if battle.map.has_node("PropAnimation"):
			seen = true
			_check(rock.cell == Vector2i(6, 5) and units[2].hit_points == hp and actor.action_left == 1,
				"바위 연출 중 위치·피해·비용은 확정 전 상태")
			moved_during_roll = moved_during_roll or units[2].position != battle.map.map_to_local(Vector2i(8, 5))
			battle.call("_unhandled_input", event)
		await process_frame
	battle.map.child_exiting_tree.disconnect(on_rock_end)
	_check(seen and rock.cell == preview.cells[-1] and units[2].hit_points == hp - 4
		and actor.action_left == 0 and not battle.map.has_node("PropAnimation"),
		"바위 연출 후 미리보기와 같은 위치·충돌4피해·비용1, 중복 입력 차단")
	_check(moved_during_roll and at_rock_end.size() == 1
		and at_rock_end[0][0] == battle.map.map_to_local(landing) and at_rock_end[0][1] == Vector2i(8, 5)
		and units[2].cell == landing and units[2].position == battle.map.map_to_local(landing)
		and not units[2].is_moving,
		"밀린 유닛은 바위와 함께 트윈으로 움직이고 바위 연출 안에서 착지 칸에 도착한다: %s" % [at_rock_end])
	for cancel: String in ["giveup", "rebuild"]:
		_reset_units()
		actions.grid.props.clear()
		actor.cell = Vector2i(5, 5)
		units[2].cell = Vector2i(8, 5)
		turns.select_unit(actor)
		rock = actions.create_prop(Vector2i(6, 5), "rock")
		hp = units[2].hit_points
		battle.call("_update_turn_ui")
		battle.call("_on_action_selected", "attack")
		battle.call("_unhandled_input", event)
		battle.call("_unhandled_input", event)
		for frame: int in range(120):
			if battle.map.has_node("PropAnimation"):
				break
			await process_frame
		_check(battle.map.has_node("PropAnimation"), "중단 검수는 바위 연출 도중 시작")
		if cancel == "giveup":
			actions.give_up()
			for marker: Node2D in battle.map.get("_prop_markers"):
				_check(not marker.visible, "포기 후 UI를 다시 그려도 애니메이션과 원본을 중복 표시하지 않음")
		else:
			battle.map.prop_impact(rock.cell, false)
			var effect: Node2D = battle.map.get_child(battle.map.get_child_count() - 1)
			battle.map.build_grid(actions.grid, battle.stages[0].tile_set, battle.stages[0])
			_check(not is_instance_valid(effect), "맵 재구축은 이전 충돌 효과를 즉시 제거")
			(battle.get("selection") as CombatSelection).choose_move(turns.current_unit, actions, Vector2i(-1, -1))
		for frame: int in range(30):
			await process_frame
		_check(not battle.map.has_node("PropAnimation") and rock.cell == Vector2i(6, 5)
			and units[2].hit_points == hp, "중단한 연출은 이후 바위 이동·피해 없이 정리")
		_check(actions.busy == (cancel == "rebuild"), "포기하면 잠금 해제, 새 세대의 잠금은 이전 호출이 변경하지 않음")
		if cancel == "rebuild":
			_check((battle.get("selection") as CombatSelection).selected_action == "move", "이전 호출은 새 세대의 선택을 변경하지 않음")
		actions.busy = false
	actions.grid.props.clear()
	_reset_units()


func _animated_move(actor: CombatUnit, cell: Vector2i, finished: Array[bool]) -> void:
	await actions.move_to(actor, cell)
	finished[0] = true


## 날아가는 화살(Arrow)이 전투 장면에 들어오는 순간을 기록한다. 느린 프레임에서는 화살이 프레임 사이에 생겼다 사라질 수 있다.
func _watch_arrow(target: CombatUnit) -> Dictionary:
	var seen: Dictionary = {}
	var on_arrow: Callable = func(node: Node) -> void:
		if node.name == &"Arrow" and not seen.has("origin"):
			seen["origin"] = node.get_meta("origin")
			seen["busy"] = actions.busy
			seen["hp"] = target.hit_points if target != null else 0
	battle.child_entered_tree.connect(on_arrow)
	seen["_callable"] = on_arrow
	return seen


## 화살이 생기거나 공격이 끝날 때까지(최대 2초) 기다리고 감시를 끝낸다. 화살을 봤으면 true다.
func _arrow_released(seen: Dictionary, finished: Array) -> bool:
	var deadline: int = Time.get_ticks_msec() + 2000
	while seen.size() <= 1 and not finished[0] and actions.busy and Time.get_ticks_msec() < deadline:
		await process_frame
	battle.child_entered_tree.disconnect(seen["_callable"])
	return seen.size() > 1


func _animated_attack(actor: CombatUnit, target: CombatUnit, finished: Array[bool]) -> void:
	await actions.attack(actor, target)
	finished[0] = true


func _test_reaction_flow() -> void:
	_reset_units()
	units[0].cell = Vector2i(4, 4)
	units[1].cell = Vector2i(0, 0)
	units[2].cell = Vector2i(8, 8)
	units[3].cell = Vector2i(5, 4)
	turns.end_turn()
	turns.end_turn()
	turns.end_turn()
	_check(turns.current_unit == units[3] and actions.can_move(units[3], Vector2i(6, 4)),
		"반응 재현 조건: 적 궁수의 이동. current=%s group=%s" % [
			turns.current_unit.get_display_name(), turns.get_current_group()])
	var messages: Array[String] = []
	var choices: Array[int] = [0]
	var on_log: Callable = func(message: String) -> void: messages.append(message)
	var on_reaction: Callable = func(kind: String, _prompt: String) -> void:
		_check(kind == "opportunity" and hud.reaction_dialog.visible, "실제 기회 공격 확인 창")
		_check(not units[3].is_moving and units[3].cell == Vector2i(5, 4)
			and units[3].position == (battle.get_node("Map") as TileMapLayer).map_to_local(Vector2i(5, 4)),
			"기회 공격을 기다리는 동안 이동 연출 전의 칸·위치 유지")
		_check(hud.reaction_dialog.get_ok_button().text == "공격"
			and hud.reaction_dialog.get_cancel_button().text == "넘기기", "기회 공격 선택 문구")
		var shared: Theme = load("res://scenes/ui_theme.tres")
		_check(hud.reaction_dialog.get_theme_stylebox("embedded_border") == shared.get_stylebox("embedded_border", "Window")
			and hud.reaction_dialog.get_ok_button().get_theme_stylebox("normal") == shared.get_stylebox("normal", "Button"),
			"반응 확인 창은 공용 테마의 틀·버튼 모양")
		var before: CombatUnit = turns.current_unit
		hud.end_button.pressed.emit()
		hud.unit_selected.emit(units[0])
		_check(hud.end_button.disabled and turns.current_unit == before, "확인 창 대기 중 턴·초상 잠금")
		var use_reaction: bool = choices[0] > 0
		choices[0] += 1
		if not use_reaction:
			hud.reaction_dialog.get_cancel_button().pressed.emit()
		else:
			hud.reaction_dialog.get_ok_button().pressed.emit()
		_check(not actions.resolve_reaction(true), "같은 반응의 중복 결정 거부")
	actions.logged.connect(on_log)
	actions.reaction_requested.connect(on_reaction)
	# 첫째 넘기기, 둘째 사용. 사용한 기회 공격은 확정 빗나감.
	await actions.move_to(units[3], Vector2i(6, 4))
	await process_frame
	_check(units[0].reaction_left == 1 and units[3].cell == Vector2i(6, 4)
		and not hud.reaction_dialog.visible and not actions.busy, "넘기기는 반응 유지와 이동 재개")
	units[3].cell = Vector2i(5, 4)
	actions.dice = ScriptedDice.new([1], ScriptedDice.attack_sides(units[0], 1, "opportunity"))
	messages.clear()
	await actions.move_to(units[3], Vector2i(6, 4))
	await process_frame
	var use_count: int = 0
	for message: String in messages:
		if "기회 공격:" in message and "사용" in message:
			use_count += 1
	_check(use_count == 1 and units[0].reaction_left == 0, "아군 반응 사용 로그·비용은 정확히 한 번")
	var opp_probe: RichTextLabel = RichTextLabel.new()
	opp_probe.bbcode_enabled = true
	opp_probe.text = "\n".join(hud.log_lines())
	_check("힘 d20 ×" in opp_probe.get_parsed_text(), "최근 로그에 기회 공격 판정이 남음")
	opp_probe.free()
	_check(choices[0] == 2 and not hud.reaction_dialog.visible and not actions.busy, "두 선택의 연결과 입력 잠금 해제")
	actions.logged.disconnect(on_log)
	actions.reaction_requested.disconnect(on_reaction)
	hud.show_reaction("counter", "반격 문구")
	_check(hud.reaction_dialog.get_ok_button().text == "반격"
		and hud.reaction_dialog.get_cancel_button().text == "넘기기", "반격 선택 문구")
	hud.reaction_dialog.get_cancel_button().pressed.emit()
	await process_frame


func _test_reaction_focus() -> void:
	var choices: Array[bool] = []
	var stale_focus_requests: Array[int] = [0]
	var on_choice: Callable = func(use_reaction: bool) -> void: choices.append(use_reaction)
	# Headless는 접근성을 지원하지 않는다. 엔진의 부모→exclusive child 포커스 전달을 모형화한다.
	var on_parent_focus: Callable = func() -> void:
		if hud.reaction_dialog.exclusive:
			stale_focus_requests[0] += 1
			hud.reaction_dialog.grab_focus()
	root.focus_entered.connect(on_parent_focus)
	hud.reaction_selected.connect(on_choice)
	for choice: String in ["cancel", "ok", "close", "escape", "stage", "result"]:
		hud.show_reaction("opportunity", "접근성 포커스 회귀")
		await process_frame
		_check(hud.reaction_dialog.visible and hud.reaction_dialog.exclusive,
			"반응 선택 중 모달 입력 유지: " + choice)
		var before: int = choices.size()
		match choice:
			"cancel":
				hud.reaction_dialog.get_cancel_button().pressed.emit()
			"ok":
				hud.reaction_dialog.get_ok_button().pressed.emit()
			"close":
				hud.reaction_dialog.notification(Window.NOTIFICATION_WM_CLOSE_REQUEST)
			"escape":
				var key: InputEventKey = InputEventKey.new()
				key.keycode = KEY_ESCAPE
				key.pressed = true
				Input.parse_input_event(key)
			"stage":
				hud.begin_stage(1, 1)
			"result":
				hud.show_result(true)
		await process_frame
		await process_frame
		_check(not hud.reaction_dialog.visible, "반응 창 닫힘: " + choice)
		var is_choice: bool = choice in ["cancel", "ok", "close", "escape"]
		_check(choices.size() == before + int(is_choice), "반응 결정 정확히 한 번 또는 화면 전환 시 미결정: " + choice)
		if is_choice:
			_check(choices.back() == (choice == "ok"), "확인만 반응 사용: " + choice)
	_check(stale_focus_requests[0] == 0, "제거된 반응 창에 접근성 포커스를 전달하지 않음")
	hud.reaction_selected.disconnect(on_choice)
	root.focus_entered.disconnect(on_parent_focus)
	hud.begin_stage(1, 1)


## #622: 전체 속도 계수의 환산과 적용 범위.
func _test_presentation_speed() -> void:
	var speed: float = CombatPresentation.PRESENTATION_SPEED
	_check(speed >= 0.5 and speed <= 0.75, "전체 속도 계수는 Issue가 정한 0.5~0.75 안: %s" % speed)
	_check(is_equal_approx(CombatPresentation.duration(0.09), 0.09 / speed), "시간은 계수로 나눠 늘어남")
	_check(is_equal_approx(CombatPresentation.fps(24.0), 24.0 * speed), "fps는 계수를 곱해 느려짐")
	var frames: SpriteFrames = units[0].get_node("Sprite").sprite_frames
	for direction: String in ["left", "right"]:
		_check(is_equal_approx(frames.get_animation_speed("move_" + direction), CombatPresentation.fps(24.0)),
			"move 애니메이션 fps에 계수 적용: " + direction)
		_check(is_equal_approx(frames.get_animation_speed("attack_" + direction), CombatPresentation.fps(12.0)),
			"attack 애니메이션 fps에 계수 적용: " + direction)
		_check(absf(frames.get_animation_speed("idle_" + direction) / CombatUnit.IDLE_FPS - 1.0) <= CombatUnit.IDLE_FPS_SPREAD + 0.001,
			"idle 애니메이션은 계수와 무관하게 기본 fps의 ±10%% 안: %s" % direction)


## 대기 동작은 유닛마다 박자가 다르다(#1042). 같은 순간에 대기로 돌아와도 그림이 함께 바뀌지 않고, 방향만 바꾸면 이어진다.
func _test_idle_offbeat() -> void:
	var group: Array[CombatUnit] = []
	for index: int in range(9):
		var unit: CombatUnit = CombatUnit.new()
		unit.kind = CombatUnit.Kind.SPIDERLING
		unit.is_ally = false
		root.add_child(unit)
		group.append(unit)
		unit.is_moving = true
	var beats: Array[float] = []
	var speeds: Dictionary[float, bool] = {}
	for unit: CombatUnit in group:
		unit.is_moving = false
		var sprite: AnimatedSprite2D = unit.get_node("Sprite")
		beats.append(sprite.frame + sprite.frame_progress)
		speeds[sprite.sprite_frames.get_animation_speed(sprite.animation)] = true
	var closest: float = 1.0
	for i: int in range(beats.size()):
		for j: int in range(i):
			# 그림이 바뀌는 순간의 차이다. 한 장만큼 어긋난 두 유닛은 같은 순간에 바뀐다.
			var gap: float = fposmod(beats[i] - beats[j], 1.0)
			closest = minf(closest, minf(gap, 1.0 - gap))
	_check(closest > 0.05, "동시에 대기로 돌아온 유닛의 그림이 서로 다른 순간에 바뀜: %.3f %s" % [closest, beats])
	_check(speeds.size() == group.size(), "대기 속도도 유닛마다 다름")
	for index: int in range(group.size()):
		var sprite: AnimatedSprite2D = group[index].get_node("Sprite")
		group[index].facing_left = false
		_check(is_equal_approx(sprite.frame + sprite.frame_progress, beats[index]) and sprite.animation == "idle_right",
			"방향만 바꾸면 대기 박자를 이음")
		group[index].free()


func _turn_tile_center(map: CombatMap) -> Vector2:
	var center: Vector2 = Vector2.ZERO
	for point: Vector2 in map._turn_tile.polygon:
		center += point / map._turn_tile.polygon.size()
	return map._turn_tile.position + center


func _turn_tile_on(unit: CombatUnit) -> bool:
	var map: CombatMap = battle.map
	return (map._turn_tile != null and map._turn_tile.visible
		and _turn_tile_center(map).is_equal_approx(map.map_to_surface(unit.cell)))


## #623: 전투 장면에서 발밑 칸 표시가 행동 유닛을 따라간다.
func _test_turn_tile_battle() -> void:
	var map: CombatMap = battle.map
	_reset_units()
	units[0].cell = Vector2i(4, 9)
	units[1].cell = Vector2i(5, 9)
	units[2].cell = Vector2i(4, 2)
	units[3].cell = Vector2i(8, 2)
	battle.call("_update_turn_ui")
	_check(turns.current_unit == units[0] and _turn_tile_on(units[0]), "아군 행동 유닛의 칸에 발밑 표시")
	_check(units[0].is_selected and not units[1].is_selected, "금색 몸 윤곽은 행동 유닛에만 켜져 있음")
	# 같은 아군 턴 묶음 안의 유닛 전환(Tab·초상)은 나타남을 다시 돌린다.
	_check(turns.select_unit(units[1]), "같은 묶음의 다른 아군을 고를 수 있음")
	battle.call("_update_turn_ui")
	_check(_turn_tile_on(units[1]) and is_zero_approx(map._turn_tile.modulate.a), "유닛 전환 때 새 칸에서 알파 0으로 나타남을 다시 시작")
	# 같은 유닛으로 다시 갱신하면 나타남을 다시 돌리지 않는다.
	var running: Tween = map._turn_tile_tween
	running.pause()
	running.custom_step(0.05)
	var halfway: float = map._turn_tile.modulate.a
	units[1].cell = Vector2i(6, 9)
	battle.call("_update_turn_ui")
	_check(_turn_tile_on(units[1]) and map._turn_tile_tween == running and is_equal_approx(map._turn_tile.modulate.a, halfway) and halfway > 0.0,
		"같은 유닛의 갱신은 칸만 옮기고 나타남을 다시 돌리지 않음")
	# 턴이 적으로 넘어오면 적도 같다.
	ScriptedDice.arrange_turns(turns, units, [units[2], units[3], units[0], units[1]])
	battle.call("_update_turn_ui")
	_check(turns.current_unit == units[2] and _turn_tile_on(units[2]) and is_zero_approx(map._turn_tile.modulate.a),
		"적 행동 유닛의 칸에도 같은 표시가 새로 나타남")
	_check(units[2].is_selected and not units[0].is_selected, "금색 몸 윤곽은 적 행동 유닛에도 지금처럼 켜짐")
	# 행동 유닛이 전투 불능이면 숨긴다.
	units[2].hit_points = 0
	battle.call("_update_turn_ui")
	_check(not map._turn_tile.visible, "행동 유닛이 전투 불능이면 숨김")
	_reset_units()
	battle.call("_update_turn_ui")
	_check(_turn_tile_on(units[0]), "다시 살아난 행동 유닛의 칸에 표시")
	# 전투 시작 전 지도 준비 중에는 아무의 턴도 아니라 그리지 않는다.
	battle.set("waiting_for_start", true)
	battle.call("_update_turn_ui")
	_check(not map._turn_tile.visible, "전투 시작 전에는 숨김")
	battle.set("waiting_for_start", false)
	battle.call("_update_turn_ui")
	_check(_turn_tile_on(units[0]) and is_zero_approx(map._turn_tile.modulate.a), "전투가 시작되면 첫 행동 유닛에서 나타남")
	# 전투가 끝나면 숨긴다.
	units[2].hit_points = 0
	units[3].hit_points = 0
	_check(actions.is_over(), "적이 모두 쓰러지면 전투가 끝남")
	# 결과 화면 같은 다른 갱신을 건드리지 않게 표시 갱신만 부른다.
	battle.call("_refresh_turn_tile")
	_check(not map._turn_tile.visible, "전투가 끝나면 숨김")
	_reset_units()
	units[0].cell = Vector2i(4, 4)
	units[1].cell = Vector2i(0, 0)
	units[2].cell = Vector2i(8, 8)
	units[3].cell = Vector2i(9, 9)
	battle.call("_update_turn_ui")
	await process_frame


## #623: 이동·점프 연출이 칸마다 도착한 칸으로 표시를 옮긴다.
func _test_turn_tile_steps() -> void:
	var map: CombatMap = battle.map
	_reset_units()
	units[0].cell = Vector2i(4, 4)
	units[1].cell = Vector2i(0, 0)
	units[2].cell = Vector2i(8, 8)
	units[3].cell = Vector2i(9, 9)
	battle.call("_update_turn_ui")
	for jump: bool in [false, true]:
		var destination: Vector2i = Vector2i(4, 3) if not jump else Vector2i(4, 2)
		var mover: CombatUnit = units[0]
		var before: Array[Tween] = get_processed_tweens()
		var presentation: CombatPresentation = battle.get("presentation") as CombatPresentation
		if jump:
			presentation.animate_jump(mover, destination)
		else:
			presentation.animate_movement(mover, destination)
		var tween: Tween = null
		for candidate: Tween in get_processed_tweens():
			if candidate not in before:
				tween = candidate
		_check(tween != null, "이동 연출 Tween이 생김: " + ("점프" if jump else "걸음"))
		if tween == null:
			continue
		var fade: Tween = map._turn_tile_tween
		tween.pause()
		tween.custom_step(0.01)
		_check(_turn_tile_on(mover) and map._turn_tile.visible and _turn_tile_center(map).is_equal_approx(map.map_to_surface(mover.cell)),
			"도착하기 전에는 출발 칸에 있음")
		tween.custom_step(1.0)
		await process_frame
		_check(_turn_tile_center(map).is_equal_approx(map.map_to_surface(destination)), "도착하면 도착한 칸으로 옮겨 감")
		_check(map._turn_tile_tween == fade, "칸을 옮겨도 나타남을 다시 돌리지 않음")
		mover.cell = destination
		battle.call("_update_turn_ui")
		_check(_turn_tile_on(mover), "행동이 끝난 갱신도 같은 칸")
	# 행동 유닛이 아닌 유닛의 이동은 표시를 옮기지 않는다.
	var other: CombatUnit = units[1]
	var stay: Vector2 = _turn_tile_center(map)
	var before_other: Array[Tween] = get_processed_tweens()
	(battle.get("presentation") as CombatPresentation).animate_movement(other, Vector2i(0, 1))
	for candidate: Tween in get_processed_tweens():
		if candidate not in before_other:
			candidate.pause()
			candidate.custom_step(1.0)
	await process_frame
	_check(_turn_tile_center(map).is_equal_approx(stay), "행동 유닛이 아닌 유닛의 이동은 표시를 옮기지 않음")
	_reset_units()
	units[0].cell = Vector2i(4, 4)
	units[1].cell = Vector2i(0, 0)
	units[2].cell = Vector2i(8, 8)
	units[3].cell = Vector2i(9, 9)
	battle.call("_update_turn_ui")
	await process_frame


func _test_presentation_move_time() -> void:
	_reset_units()
	units[0].cell = Vector2i(4, 4)
	units[1].cell = Vector2i(0, 0)
	units[2].cell = Vector2i(8, 8)
	units[3].cell = Vector2i(9, 9)
	battle.call("_update_turn_ui")
	# 프레임 시간에 기대지 않고 이동 Tween을 멈춘 뒤 직접 진행시켜 길이를 잰다. 시간 재기는 CI의 긴 프레임에서 흔들린다.
	var before: Array[Tween] = get_processed_tweens()
	var finished: Array[bool] = [false]
	(battle.get("presentation") as CombatPresentation).animate_movement(units[0], Vector2i(4, 3))
	var tween: Tween = null
	for candidate: Tween in get_processed_tweens():
		if candidate not in before:
			tween = candidate
	var base: float = CombatPresentation.MOVE_STEP_TIME
	var expected: float = CombatPresentation.duration(base)
	_check(tween != null, "한 칸 이동은 Tween으로 움직임")
	if tween != null:
		tween.pause()
		tween.finished.connect(func() -> void: finished[0] = true)
		# 기대 길이 바로 앞까지 진행하면 아직 움직이고, 조금 더 가면 끝나야 한다.
		var first: float = expected - 0.002
		tween.custom_step(first)
		_check(not finished[0], "한 칸 이동은 계수 적용 시간 %s초 직전까지 끝나지 않는다(기본 %s초)" % [expected, base])
		# custom_step은 더하는 시간이라 남은 시간만 진행한다.
		tween.custom_step(expected - first + 0.002)
		_check(finished[0], "한 칸 이동은 계수 적용 시간 %s초 안에 끝난다" % expected)
	await process_frame
	await process_frame
	_check(Engine.time_scale == 1.0, "전체 속도는 Engine.time_scale을 바꾸지 않음")


func _place_units(cells: Array[Vector2i]) -> void:
	_reset_units()
	actions.grid.props.clear()
	for index: int in range(cells.size()):
		units[index].cell = cells[index]
	battle.call("_update_turn_ui")


## 바위에 두 칸 밀린 유닛은 바위와 함께 한 번만 옮겨진다. 판정이 한 칸씩 뒤따를 때 되돌아가지 않는다.
func _test_rock_pushes_two_cells() -> void:
	_place_units([Vector2i(5, 5), Vector2i(0, 0), Vector2i(7, 5), Vector2i(9, 9)])
	var target: CombatUnit = units[2]
	turns.select_unit(units[0])
	var rock: CombatGrid.Prop = actions.create_prop(Vector2i(6, 5), "rock")
	var state: Dictionary = {"x": target.position.x, "back": false}
	var watch: Callable = func() -> void:
		state["back"] = state["back"] or target.position.x < float(state["x"]) - 0.01
		state["x"] = target.position.x
	process_frame.connect(watch)
	await actions.attack_prop(units[0], rock)
	await create_timer(0.4).timeout
	process_frame.disconnect(watch)
	_check(CombatGrid.distance(target.cell, Vector2i(7, 5)) >= 2 and not state["back"]
		and target.position.is_equal_approx(battle.map.map_to_local(target.cell)),
		"두 칸 밀린 유닛은 되돌아가지 않고 마지막 칸에 선다: %s" % target.cell)


## 만능팔에 낭떠러지로 끌려가면 굴림이 결과를 보일 때까지 제자리에 섰다가 떨어진다.
func _test_pulled_into_pit_after_the_roll() -> void:
	_place_units([Vector2i(8, 5), Vector2i(7, 6), Vector2i(5, 5), Vector2i(9, 9)])
	var ally: CombatUnit = units[0]
	var pit: Vector2i = Vector2i(6, 5)
	actions.grid.pits.append(pit)
	var from: Vector2 = battle.map.map_to_surface(ally.cell)
	var before: Array[Node] = battle.hit_effects.get_children()
	var settled: Array[bool] = [false]
	var on_settled: Callable = func(_roll: CombatDiceRoll) -> void: settled[0] = true
	battle.dice_view.settled.connect(on_settled)
	actions.resolution.roll_save(ally, "pull", 99)
	actions.resolution.show_roll_in_background(actions.resolution.save_roll(ally, "pull", 99))
	actions.resolution.land(ally, pit)
	var ghost: Sprite2D = null
	for child: Node in battle.hit_effects.get_children():
		if child not in before and child is Sprite2D:
			ghost = child as Sprite2D
	_check(ghost != null and ally.hit_points == 0, "낙사는 바로 확정되고 그 자리에 잔상이 선다")
	_check(battle.presentation.reaction_icons().is_empty(), "주사위가 멈추기 전에는 옆 아군이 놀라지 않는다")
	var stood: bool = true
	while not settled[0] and is_instance_valid(ghost):
		stood = stood and ghost.position == from and ghost.modulate == Color.WHITE
		await process_frame
	_check(settled[0] and stood, "주사위가 멈추기 전에는 끌리거나 쓰러지지 않는다")
	var fell_at_pit: bool = false
	for _frame: int in range(600):
		if not is_instance_valid(ghost):
			break
		fell_at_pit = fell_at_pit or ghost.position.is_equal_approx(battle.map.map_to_surface(pit))
		await process_frame
	battle.dice_view.settled.disconnect(on_settled)
	_check(fell_at_pit and not is_instance_valid(ghost), "굴림이 끝나면 낭떠러지로 미끄러져 떨어진다")
	actions.grid.pits.erase(pit)
	await _until_rolls_end()


## 옮겨진 뒤에 생긴 굴림(새 칸의 기름)은 미끄러짐을 붙잡지 않는다.
func _test_glide_ignores_later_rolls() -> void:
	_place_units([Vector2i(5, 5), Vector2i(4, 5), Vector2i(8, 8), Vector2i(9, 9)])
	var ally: CombatUnit = units[0]
	turns.select_unit(units[1])
	var settled: Array[bool] = [false]
	var on_settled: Callable = func(_roll: CombatDiceRoll) -> void: settled[0] = true
	battle.dice_view.settled.connect(on_settled)
	_check(actions.shove(units[1], ally) and ally.cell == Vector2i(6, 5), "아군을 한 칸 민다")
	actions.resolution.perform_background_save(ally, CombatUnit.Ability.FINESSE, 4)
	while battle.presentation.is_gliding(ally):
		await process_frame
	battle.dice_view.settled.disconnect(on_settled)
	_check(not settled[0] and ally.position.is_equal_approx(battle.map.map_to_local(ally.cell)),
		"나중에 생긴 굴림을 기다리지 않고 새 칸에 선다")
	await _until_rolls_end()


## 맞은 유닛의 굴림이 차례를 기다리고 있어도 피해 숫자는 바로 뜬다.
func _test_hit_ignores_queued_rolls() -> void:
	_place_units([Vector2i(4, 5), Vector2i(4, 6), Vector2i(8, 8), Vector2i(9, 9)])
	for unit: CombatUnit in [units[0], units[0], units[1]]:
		actions.resolution.perform_background_save(unit, CombatUnit.Ability.HEALTH, 10)
	await process_frame
	var before: int = battle.presentation.feedback_popups().size()
	actions.feedback.emit(units[1], "3")
	_check(battle.presentation.feedback_popups().size() == before + 1, "먼저 줄 선 굴림은 피해 숫자를 미루지 않는다")
	actions.resolution.perform_background_save(units[1], CombatUnit.Ability.HEALTH, 10)
	actions.feedback.emit(units[1], "저항")
	_check(battle.presentation.feedback_popups().size() == before + 1, "방금 시작한 굴림의 결과는 주사위가 멈춘 뒤에 뜬다")
	await _until_rolls_end()


## 밀치기를 버틴 `저항`은 미는 몸이 닿은 뒤에 뜬다.
func _test_resist_after_the_touch() -> void:
	_place_units([Vector2i(4, 5), Vector2i(0, 0), Vector2i(5, 5), Vector2i(9, 9)])
	turns.select_unit(units[0])
	var pusher: CombatUnit = units[0]
	var previous: CombatDice = actions.dice
	# 가장 큰 눈이 절대성공이면 DC와 상관없이 버틴다.
	units[2].absolute_faces[CombatActionRules.SAVE_ABILITIES["shove"]] = 1
	actions.dice = ScriptedDice.new([10])
	var before: int = battle.presentation.feedback_popups().size()
	_check(actions.shove(pusher, units[2]) and units[2].cell == Vector2i(5, 5), "밀치기를 버티는 상황을 만든다")
	actions.dice = previous
	units[2].absolute_faces.erase(CombatActionRules.SAVE_ABILITIES["shove"])
	_check(battle.presentation.feedback_popups().size() == before, "몸이 닿기 전에는 `저항`이 뜨지 않는다")
	var leaned: float = 0.0
	for _frame: int in range(300):
		if battle.presentation.feedback_popups().size() > before:
			break
		leaned = maxf(leaned, pusher.pose_offset.length())
		await process_frame
	_check(battle.presentation.feedback_popups().size() == before + 1 and leaned > 1.0, "몸이 닿으면 `저항`이 뜬다: %.1f" % leaned)
	await create_timer(0.5).timeout


## 치켜든 채 기다리는 동안 몸이 오르내리고, 연출을 정리하면 멈춘다.
func _test_breathing() -> void:
	_place_units([Vector2i(4, 5), Vector2i(0, 0), Vector2i(5, 5), Vector2i(9, 9)])
	var actor: CombatUnit = units[0]
	await actions.attack_animation.call(actor, units[2])
	_check(await _heights(actor) == 2, "굴림을 기다리는 동안 몸이 한 단계씩 오르내린다")
	battle.presentation.clear_feedback()
	_check(await _heights(actor) == 1 and actor.pose_offset == Vector2.ZERO, "연출을 정리하면 숨쉬기를 멈추고 제자리에 선다")


## 기다리는 동안 본 그림이 CHARGE_FRAMES의 차례대로 바뀌어 다 치켜든 그림에서 끝나는지. 짧은 첫 그림은 보지 못할 수 있다.
func _charges(seen: Array) -> bool:
	var order: Array = []
	for frame: int in seen:
		if order.is_empty() or order.back() != frame:
			order.append(frame)
	var expected: Array = CombatPresentation.CHARGE_FRAMES.map(func(step: Array) -> int: return step[0])
	return order.size() >= 2 and order == expected.slice(-order.size())


## 화살은 거리가 달라도 빠르기가 같다. 아주 가깝거나 멀 때만 시간을 막는다.
func _test_arrow_speed() -> void:
	_check(is_equal_approx(CombatPresentation.arrow_flight(90.0) / CombatPresentation.arrow_flight(45.0), 2.0), "두 배 먼 곳은 두 배 걸린다")
	_check(CombatPresentation.arrow_flight(1.0) == CombatPresentation.ARROW_FLIGHT_MIN
		and CombatPresentation.arrow_flight(1000.0) == CombatPresentation.ARROW_FLIGHT_MAX, "비행 시간의 아래와 위")


## 폭죽 화살은 내성굴림과 피해보다 먼저, 화살이 떨어진 칸들에서 터지는 효과가 보인다.
func _test_firework_bursts_on_landing() -> void:
	_reset_units()
	actions.grid.props.clear()
	_place_units([Vector2i(9, 9), Vector2i(5, 5), Vector2i(5, 2), Vector2i(0, 9)])
	var archer: CombatUnit = units[1]
	archer.kind = CombatUnit.Kind.ARCHER
	CombatActionRules.restore_combat_uses(archer)
	ScriptedDice.arrange_turns(turns, units, [archer])
	units[2].hit_points = 1000
	var bursts: Array[int] = []
	var effects: Node = battle.get("presentation").get("_hit_effects")
	var on_effect: Callable = func(node: Node) -> void:
		var effect: AnimatedSprite2D = node as AnimatedSprite2D
		if effect != null and "ignite" in effect.sprite_frames.get_frame_texture(&"play", 0).resource_path:
			bursts.append(units[2].hit_points)
	effects.child_entered_tree.connect(on_effect)
	var area: int = actions.aim_area(archer, "firework_arrow", units[2].cell).size()
	await actions.firework_arrow(archer, units[2].cell)
	await _until_rolls_end()
	effects.child_entered_tree.disconnect(on_effect)
	_check(area > 1 and bursts.size() == area and bursts.count(1000) == area and units[2].hit_points < 1000,
		"폭죽은 떨어진 칸마다 피해보다 먼저 터진다: %d %s %d" % [area, bursts, units[2].hit_points])


## 시위를 당기는 사이에 굴림을 넘기면 바로 쏘고 당기던 그림으로 돌아가지 않는다. 전투를 포기하면 쏘지 않는다.
func _test_draw_interrupted() -> void:
	_reset_units()
	actions.grid.props.clear()
	_place_units([Vector2i(9, 9), Vector2i(5, 5), Vector2i(5, 2), Vector2i(0, 9)])
	var archer: CombatUnit = units[1]
	archer.kind = CombatUnit.Kind.ARCHER
	CombatActionRules.restore_combat_uses(archer)
	ScriptedDice.arrange_turns(turns, units, [archer])
	units[2].hit_points = 1000
	var sprite: AnimatedSprite2D = archer.get_node("Sprite")
	var arrows: Array[int] = []
	var bursts: Array[int] = []
	# 화살이 떠난 뒤 공격 그림의 장.
	var after: Array[int] = []
	var on_shot: Callable = func(node: Node) -> void:
		if node.name == &"Arrow":
			arrows.append(sprite.frame)
	var on_burst: Callable = func(_cells: Array[Vector2i]) -> void: bursts.append(1)
	var watch: Callable = func() -> void:
		if not arrows.is_empty() and sprite.animation.begins_with("attack") and (after.is_empty() or after[-1] != sprite.frame):
			after.append(sprite.frame)
	battle.child_entered_tree.connect(on_shot)
	actions.exploded.connect(on_burst)
	process_frame.connect(watch)
	actions.attack(archer, units[2])
	await create_timer(0.1).timeout
	_check(arrows.is_empty() and battle.dice_view.visible and sprite.frame in [0, 5], "당기는 중에 넘긴다: %d" % sprite.frame)
	battle.dice_view.skip()
	while actions.busy:
		await process_frame
	await _until_rolls_end()
	process_frame.disconnect(watch)
	_check(arrows.size() == 1 and not after.is_empty() and after.all(func(frame: int) -> bool: return frame >= CombatUnit.SWING_RAISED_FRAME)
		and after == _sorted(after), "넘기면 바로 쏘고 당기던 장으로 돌아가지 않는다: %s %s" % [arrows, after])
	arrows.clear()
	CombatActionRules.restore_uses(archer)
	archer.action_left = 1
	actions.firework_arrow(archer, units[2].cell)
	await create_timer(0.1).timeout
	_check(actions.busy and arrows.is_empty(), "폭죽 화살을 당기는 중")
	actions.give_up()
	await create_timer(1.0).timeout
	_check(arrows.is_empty() and bursts.is_empty() and units[2].hit_points > 900 and not sprite.animation.begins_with("attack"),
		"포기하면 쏘지 않고 자세를 푼다: %s %s" % [arrows, bursts])
	battle.child_entered_tree.disconnect(on_shot)
	actions.exploded.disconnect(on_burst)


func _sorted(frames: Array[int]) -> Array[int]:
	var result: Array[int] = frames.duplicate()
	result.sort()
	return result


func _heights(actor: CombatUnit) -> int:
	var heights: Dictionary[float, bool] = {}
	var watch: Callable = func() -> void: heights[actor.pose_offset.y] = true
	process_frame.connect(watch)
	await create_timer(0.8).timeout
	process_frame.disconnect(watch)
	return heights.size()


func _until_rolls_end() -> void:
	for _frame: int in range(2000):
		if not battle.dice_view.visible:
			break
		await process_frame
	await create_timer(0.3).timeout
