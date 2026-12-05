extends SceneTree
## #836: 전투 이동 중 프레임 시간 측정. 성능 합격 기준이 아니라 고치기 전후를 비교하는 같은 명령이다.
## 실행: `godot --headless --path . --script res://tests/frame_time_qa.gd -- --stage=0 [--trips=5] [--trace]`
## #840 확장: `--scenario=move|enemy|fast|hover|effects`(기본 move), `--large`(28×20 맵), `--threat`(위협 범위 켬), `--actor=<n>`(move·hover·effects의 아군 순번).
## hover: 헤드리스에서도 Input.parse_input_event의 마우스 이동이 GUI 호버(mouse_entered)와 battle._input까지 닿음을 확인했다(#840).
## 인자 없이 `--stage=N`만 주면 기존 `[FRAME_TIME]` 줄과 같다. 확장 인자를 주면 같은 줄 끝에 scenario·large·threat·actor 키가 붙는다.
## 실제 GPU: `--headless` 대신 `--resolution 1280x720 --disable-vsync`(또는 1920x1080)로 창을 띄워 같은 스크립트를 돌린다.
## 아군 한 명이 가장 먼 도달 칸까지 왕복한다. 적 AI는 멈추고 이동 연출만 잰다.
## 헤드리스는 그리기·GPU 비용을 재지 않는다. 스크립트·노드 갱신(CPU) 비용만 잰다.
## 끊김 지표는 칸 도착 프레임이다. 칸 하나에 한 번 튀므로 가장 긴 프레임을 칸 수만큼 골라 그 중앙값(step_spike_median_ms)을 낸다.
## 쉬는 프레임의 2배를 넘는 수(spikes)는 헤드리스처럼 쉬는 프레임이 일정할 때만 뜻이 있다. 창에서는 step_spike_median_ms를 본다.
const ScriptedDice = preload("scripted_dice.gd")
## 이 배수보다 긴 프레임을 튄 프레임으로 센다. 기준은 쉬는 동안의 중앙값이다.
const SPIKE_FACTOR: float = 2.0
const LargeMapBattle = preload("large_map_battle.gd")
const SCENARIOS: Array[String] = ["move", "enemy", "fast", "hover", "effects"]
## 적 턴·4배속 시나리오가 기다리는 최대 실제 시간(ms). 프레임 수로 세면 창 모드 400fps에서 정상 적 턴(약 18~21초)도 넘는다.
const MAX_WAIT_MS: int = 120_000
## 창 모드에서 측정 전에 기다리는 실제 시간(ms). 장면 시작 직후 1~2초의 CPU 급등을 뺀다. 헤드리스는 기존 수치와 맞추려고 기다리지 않는다.
const WINDOW_SETTLE_MS: int = 2000

var samples: Array[int] = []
var recording: bool = false
var last_usec: int = 0
## 한 프레임에 돈 화면 갱신(battle.turn_ui_updated) 수. 신호가 있을 때만 센다.
var updates_this_frame: int = 0
var updates_max: int = 0
var arrivals: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var stage_index: int = 0
	var trips: int = 5
	var scenario: String = "move"
	var actor_index: int = 0
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--stage="):
			stage_index = int(arg.trim_prefix("--stage="))
		elif arg.begins_with("--trips="):
			trips = int(arg.trim_prefix("--trips="))
		elif arg.begins_with("--scenario="):
			scenario = arg.trim_prefix("--scenario=")
		elif arg.begins_with("--actor="):
			actor_index = int(arg.trim_prefix("--actor="))
	var large: bool = "--large" in OS.get_cmdline_user_args()
	var threat: bool = "--threat" in OS.get_cmdline_user_args()
	if large and stage_index != 0:
		_fail("--large only supports --stage=0")
		return
	if scenario not in SCENARIOS:
		_fail("unknown scenario %s" % scenario)
		return
	GameSave.autosave = false
	GameSave.path = "user://frame-time-qa/save.bin"
	GameSettings.path = "user://frame-time-qa/settings.cfg"
	var game: Node = LargeMapBattle.instantiate_game() if large else (load("res://scenes/game.tscn") as PackedScene).instantiate()
	GameSave.autosave = false
	root.add_child(game)
	current_scene = game
	var battle: Node = game.get_node("Battle")
	(battle.get("progress") as CombatActProgress).stage_index = stage_index
	battle.call("_start_stage", true)
	battle.call("start_battle")
	battle.set_process(false)
	var actions: CombatActions = battle.get("actions")
	var turns: CombatTurns = battle.get("turns")
	var units: Array[CombatUnit] = battle.get("units")
	var party: Array = battle.get("party")
	if actor_index < 0 or actor_index >= party.size():
		_fail("no party member %d" % actor_index)
		return
	var actor: CombatUnit = party[actor_index]
	if threat:
		battle.set("threat_visible", true)
	if battle.has_signal("turn_ui_updated"):
		battle.connect("turn_ui_updated", func() -> void: updates_this_frame += 1)
	var enemies: Array[CombatUnit] = []
	enemies.assign(units.filter(func(unit: CombatUnit) -> bool: return not unit.is_ally))
	var first_group: Array[CombatUnit] = [actor]
	if scenario in ["enemy", "fast"]:
		first_group = enemies
	ScriptedDice.arrange_turns(turns, units, first_group)
	battle.call("_update_turn_ui")
	await _frames(10)
	if DisplayServer.get_name() != "headless":
		var settle_until: int = Time.get_ticks_msec() + WINDOW_SETTLE_MS
		while Time.get_ticks_msec() < settle_until:
			await process_frame
	if scenario != "move":
		await _run_scenario(scenario, battle, actor, stage_index, large, threat, actor_index)
		return
	var origin: Vector2i = actor.cell
	var reach: Dictionary[Vector2i, int] = actions.reachable_cells(actor)
	var target: Vector2i = origin
	for cell: Vector2i in reach:
		if reach[cell] > reach.get(target, 0) or (reach[cell] == reach.get(target, 0) and cell < target):
			target = cell
	if target == origin or not actions.can_move(actor, target):
		_fail("no reachable destination for stage %d" % stage_index)
		return
	process_frame.connect(_sample)
	updates_this_frame = 0
	recording = true
	last_usec = Time.get_ticks_usec()
	await _frames(120)
	recording = false
	var idle: Array[int] = samples.duplicate()
	idle.sort()
	var baseline: int = idle[idle.size() / 2]
	samples.clear()
	var steps: int = 0
	for trip: int in range(trips * 2):
		actor.refill_turn_resources()
		battle.call("_update_turn_ui")
		await _frames(2)
		var destination: Vector2i = target if trip % 2 == 0 else origin
		if not actions.can_move(actor, destination):
			_fail("cannot move to %s on trip %d" % [str(destination), trip])
			return
		steps += actions.grid.path_to(actor, destination).size()
		updates_this_frame = 0
		recording = true
		last_usec = Time.get_ticks_usec()
		var moving: Array[bool] = [true]
		var walk: Callable = func() -> void:
			await actions.move_to(actor, destination)
			moving[0] = false
		walk.call()
		while moving[0]:
			await process_frame
		recording = false
	var spikes: Array[int] = []
	for value: int in samples:
		if value > baseline * SPIKE_FACTOR:
			spikes.append(value)
	spikes.sort()
	if "--trace" in OS.get_cmdline_user_args():
		print("[FRAME_TRACE] ", ",".join(samples.map(func(value: int) -> String: return "%.1f" % (value / 1000.0))))
	var longest: Array[int] = samples.duplicate()
	longest.sort()
	longest = longest.slice(maxi(longest.size() - steps, 0))
	print(("[FRAME_TIME] stage=%d steps=%d idle_median_ms=%.2f frames=%d step_spike_median_ms=%.2f spikes=%d spike_median_ms=%.2f spike_max_ms=%.2f over_16_7ms=%d" % [
		stage_index, steps, baseline / 1000.0, samples.size(),
		longest[longest.size() / 2] / 1000.0 if not longest.is_empty() else 0.0, spikes.size(),
		spikes[spikes.size() / 2] / 1000.0 if not spikes.is_empty() else 0.0,
		spikes[-1] / 1000.0 if not spikes.is_empty() else 0.0,
		samples.filter(func(value: int) -> bool: return value > 16_667).size()]
		+ _suffix(scenario, large, threat, actor_index)))
	quit(0)


## 기본 조건(move·큰 맵 아님·위협 범위 아님·전사)이면 빈 문자열이라 기존 줄과 같다.
func _suffix(scenario: String, large: bool, threat: bool, actor_index: int) -> String:
	if scenario == "move" and not large and not threat and actor_index == 0:
		return ""
	var text: String = " scenario=%s large=%d threat=%d actor=%d" % [scenario, int(large), int(threat), actor_index]
	if battle_has_update_signal:
		text += " updates_max=%d" % updates_max
	return text


var battle_has_update_signal: bool = false


## 적 턴·4배속·호버·이펙트 시나리오. 칸 도착 수는 이동 연출 호출 수로 센다.
func _run_scenario(scenario: String, battle: Node, actor: CombatUnit, stage_index: int, large: bool, threat: bool, actor_index: int) -> void:
	battle_has_update_signal = battle.has_signal("turn_ui_updated")
	var actions: CombatActions = battle.get("actions")
	var turns: CombatTurns = battle.get("turns")
	var units: Array[CombatUnit] = battle.get("units")
	var inner: Callable = actions.movement_animation
	if inner.is_valid():
		actions.movement_animation = func(unit: CombatUnit, cell: Vector2i) -> void:
			arrivals += 1
			await inner.call(unit, cell)
	# 반응 확인 창은 자동으로 거절한다(측정 편의).
	actions.reaction_requested.connect(func(_kind: String, _prompt: String) -> void:
		actions.resolve_reaction.call_deferred(false))
	process_frame.connect(_sample)
	var max_scale: float = 1.0
	var mouse_events: int = 0
	var attacks: int = 0
	if scenario == "fast":
		_press_space(true)
	updates_this_frame = 0
	recording = true
	last_usec = Time.get_ticks_usec()
	match scenario:
		"enemy", "fast":
			battle.set_process(true)
			var started_ms: int = Time.get_ticks_msec()
			var finished: bool = false
			while Time.get_ticks_msec() - started_ms < MAX_WAIT_MS:
				await process_frame
				max_scale = maxf(max_scale, Engine.time_scale)
				if actions.is_over() or (turns.current_unit != null and turns.current_unit.is_ally and not battle.get("_enemy_turn_running")):
					finished = true
					break
			battle.set_process(false)
			if not finished:
				recording = false
				_fail("enemy turn did not finish in %d ms" % MAX_WAIT_MS)
				return
		"hover":
			var camera_to_screen: Transform2D = battle.get_canvas_transform()
			var map: CombatMap = battle.get("map")
			for cell: Vector2i in map.get_used_cells():
				var motion: InputEventMouseMotion = InputEventMouseMotion.new()
				motion.position = camera_to_screen * map.to_global(map.map_to_surface(cell))
				motion.global_position = motion.position
				Input.parse_input_event(motion)
				mouse_events += 1
				await process_frame
		"effects":
			var targets: Array[CombatUnit] = []
			targets.assign(units.filter(func(unit: CombatUnit) -> bool: return not unit.is_ally and unit.hit_points > 0))
			actions.dice = ScriptedDice.new([]).then_seeded()
			for target: CombatUnit in targets.slice(0, 3):
				for round_index: int in range(3):
					if target.hit_points <= 0 or actions.is_over():
						break
					actor.refill_turn_resources()
					actor.cell = _free_cell_near(actions, actor, target, battle.get("map").get_used_cells())
					recording = false
					battle.call("_update_turn_ui")
					await process_frame
					updates_this_frame = 0
					recording = true
					last_usec = Time.get_ticks_usec()
					await actions.attack(actor, target)
					attacks += 1
					for i: int in range(20):
						await process_frame
					recording = false
	recording = false
	if scenario == "fast":
		_press_space(false)
		if max_scale < 4.0:
			_fail("fast scenario never reached 4x time scale (max %.1f)" % max_scale)
			return
	if samples.is_empty():
		_fail("no frames recorded")
		return
	var sorted: Array[int] = samples.duplicate()
	sorted.sort()
	var count: int = maxi(mouse_events if scenario == "hover" else attacks if scenario == "effects" else arrivals, 1)
	var longest: Array[int] = sorted.slice(maxi(sorted.size() - count, 0))
	print("[FRAME_TIME] stage=%d steps=%d frames=%d step_spike_median_ms=%.2f spike_max_ms=%.2f over_16_7ms=%d over_33_3ms=%d%s time_scale_max=%.1f" % [
		stage_index, arrivals, samples.size(), longest[longest.size() / 2] / 1000.0, sorted[-1] / 1000.0,
		samples.filter(func(value: int) -> bool: return value > 16_667).size(),
		samples.filter(func(value: int) -> bool: return value > 33_333).size(),
		_suffix(scenario, large, threat, actor_index), max_scale])
	quit(0)


## 대상을 쏠 수 있는 비어 있는 칸 중 대상에 가장 가까운 칸. 지금 자리에서 쏠 수 있으면 그대로 둔다.
func _free_cell_near(actions: CombatActions, actor: CombatUnit, target: CombatUnit, cells: Array[Vector2i]) -> Vector2i:
	if actions.can_target(actor, target, "attack"):
		return actor.cell
	var best: Vector2i = actor.cell
	var best_distance: int = 1 << 30
	for cell: Vector2i in cells:
		var distance: int = absi(cell.x - target.cell.x) + absi(cell.y - target.cell.y)
		if distance < best_distance and actions.grid.unit_at(cell) == null and actions.can_target(actor, target, "attack", cell):
			best = cell
			best_distance = distance
	return best


func _press_space(pressed: bool) -> void:
	var key: InputEventKey = InputEventKey.new()
	key.keycode = KEY_SPACE
	key.physical_keycode = KEY_SPACE
	key.pressed = pressed
	Input.parse_input_event(key)


## assert는 _run만 멈추고 프로세스를 남긴다. 비교하는 쪽이 실패를 알도록 종료 코드로 끝낸다.
func _fail(message: String) -> void:
	push_error("[FRAME_TIME] " + message)
	quit(1)


func _sample() -> void:
	if not recording:
		updates_this_frame = 0
		return
	var now: int = Time.get_ticks_usec()
	samples.append(now - last_usec)
	last_usec = now
	updates_max = maxi(updates_max, updates_this_frame)
	updates_this_frame = 0


func _frames(count: int) -> void:
	for i: int in range(count):
		await process_frame
