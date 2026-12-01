extends SceneTree
## #836: 전투 이동 중 프레임 시간 측정. 성능 합격 기준이 아니라 고치기 전후를 비교하는 같은 명령이다.
## 실행: `godot --headless --path . --script res://tests/frame_time_qa.gd -- --stage=0 [--trips=5] [--trace]`
## 실제 GPU: `--headless` 대신 `--resolution 1280x720 --disable-vsync`(또는 1920x1080)로 창을 띄워 같은 스크립트를 돌린다.
## 아군 한 명이 가장 먼 도달 칸까지 왕복한다. 적 AI는 멈추고 이동 연출만 잰다.
## 헤드리스는 그리기·GPU 비용을 재지 않는다. 스크립트·노드 갱신(CPU) 비용만 잰다.
## 끊김 지표는 칸 도착 프레임이다. 칸 하나에 한 번 튀므로 가장 긴 프레임을 칸 수만큼 골라 그 중앙값(step_spike_median_ms)을 낸다.
## 쉬는 프레임의 2배를 넘는 수(spikes)는 헤드리스처럼 쉬는 프레임이 일정할 때만 뜻이 있다. 창에서는 step_spike_median_ms를 본다.
const ScriptedDice = preload("scripted_dice.gd")
## 이 배수보다 긴 프레임을 튄 프레임으로 센다. 기준은 쉬는 동안의 중앙값이다.
const SPIKE_FACTOR: float = 2.0

var samples: Array[int] = []
var recording: bool = false
var last_usec: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var stage_index: int = 0
	var trips: int = 5
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--stage="):
			stage_index = int(arg.trim_prefix("--stage="))
		elif arg.begins_with("--trips="):
			trips = int(arg.trim_prefix("--trips="))
	GameSave.autosave = false
	GameSave.path = "user://frame-time-qa/save.bin"
	GameSettings.path = "user://frame-time-qa/settings.cfg"
	var game: Node = (load("res://scenes/game.tscn") as PackedScene).instantiate()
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
	var actor: CombatUnit = (battle.get("party") as Array)[0]
	ScriptedDice.arrange_turns(turns, units, [actor])
	battle.call("_update_turn_ui")
	await _frames(10)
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
	print("[FRAME_TIME] stage=%d steps=%d idle_median_ms=%.2f frames=%d step_spike_median_ms=%.2f spikes=%d spike_median_ms=%.2f spike_max_ms=%.2f over_16_7ms=%d" % [
		stage_index, steps, baseline / 1000.0, samples.size(),
		longest[longest.size() / 2] / 1000.0 if not longest.is_empty() else 0.0, spikes.size(),
		spikes[spikes.size() / 2] / 1000.0 if not spikes.is_empty() else 0.0,
		spikes[-1] / 1000.0 if not spikes.is_empty() else 0.0,
		samples.filter(func(value: int) -> bool: return value > 16_667).size()])
	quit(0)


## assert는 _run만 멈추고 프로세스를 남긴다. 비교하는 쪽이 실패를 알도록 종료 코드로 끝낸다.
func _fail(message: String) -> void:
	push_error("[FRAME_TIME] " + message)
	quit(1)


func _sample() -> void:
	if not recording:
		return
	var now: int = Time.get_ticks_usec()
	samples.append(now - last_usec)
	last_usec = now


func _frames(count: int) -> void:
	for i: int in range(count):
		await process_frame
