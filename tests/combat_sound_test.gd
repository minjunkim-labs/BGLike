extends SceneTree
## 전투·UI 효과음(#628): cue 표, 재질·지형 판정, 사건 연결, 치명타, 재실행 무음, UI 소리를 검사한다.
## headless는 Dummy 오디오라 들리는 것은 확인하지 못한다. 무엇이 났는지는 played 신호로 본다.

const ScriptedDice = preload("res://tests/scripted_dice.gd")
const MAX_SHORT_SECONDS: float = 1.2
## 막과 보스전이 시작될 때 한 번 나는 소리는 막 카드와 이름표가 떠 있는 동안 이어진다.
const LONG_CUES: Dictionary[StringName, float] = {&"act_start": 2.0, &"boss_intro": 1.5}
## 갈래를 두는 전투 cue(#630). 전투 소리는 1.08, 주사위 굴림은 1.06.
const VARIANT_CUES: Array[StringName] = [
	&"hit_flesh", &"hit_metal", &"hit_wood", &"hit_stone", &"miss",
	&"step_dirt", &"step_stone", &"step_water", &"jump", &"land",
	&"bow_shot", &"shove", &"poison_tick", &"crate_break", &"rock_break",
]

var checks: int = 0
var failures: int = 0
var battle: Node2D
var sounds: CombatSounds
var actions: CombatActions
var turns: CombatTurns
var units: Array[CombatUnit]
var heard: Array[StringName] = []
## 자동 로드는 --script 실행에서 식별자로 컴파일되지 않아 경로로 찾는다.
var ui_sounds: Node


func _initialize() -> void:
	_run.call_deferred()


func _check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error(message)


func _run() -> void:
	create_timer(60.0).timeout.connect(func() -> void:
		push_error("Combat sound watchdog expired")
		quit(1))
	var main: Node = (load("res://scenes/game.tscn") as PackedScene).instantiate()
	battle = main.get_node("Battle") as Node2D
	battle.stages[0] = load("res://scenes/combat/stage.tres") as CombatStage
	root.add_child(main)
	current_scene = main
	battle.set_process(false)
	await process_frame
	ui_sounds = root.get_node_or_null("UiSounds")
	_check(ui_sounds != null, "UiSounds 자동 로드가 있음")
	if ui_sounds == null:
		quit(1)
		return
	sounds = battle.get("sounds") as CombatSounds
	actions = battle.get("actions") as CombatActions
	turns = battle.get("turns") as CombatTurns
	units = battle.get("units")
	sounds.played.connect(func(cue: StringName) -> void: heard.append(cue))
	_test_sound_variants()
	_test_cue_table()
	_test_material_cues()
	_test_ground_cues()
	await _test_battle_events()
	_test_fast_skips()
	_test_fast_play()
	_test_ui_cue_table()
	await _test_ui_sounds()
	sounds.stop_all()
	await create_timer(0.3).timeout
	main.queue_free()
	await process_frame
	print("combat sound checks: %d, failures: %d" % [checks, failures])
	quit(0 if failures == 0 else 1)


func _expect(label: String, cues: Array[StringName]) -> void:
	_check(heard == cues, "%s: 기대 %s, 실제 %s" % [label, cues, heard])
	heard.clear()


## seam 1: 갈래 스트림을 만드는 SoundVariants.
func _test_sound_variants() -> void:
	var dir: String = "res://scenes/combat/audio/"
	_check(SoundVariants.variant_paths(dir, "hit_flesh", 3) == PackedStringArray([
		dir + "hit_flesh.ogg", dir + "hit_flesh_2.ogg", dir + "hit_flesh_3.ogg"]), "갈래 경로 이름 규칙")
	_check(SoundVariants.variant_paths(dir, "heal", 1) == PackedStringArray([dir + "heal.ogg"]), "갈래 하나면 원본 경로만")
	var single: AudioStream = SoundVariants.build(PackedStringArray([dir + "heal.ogg"]), 1.08)
	_check(single is AudioStreamOggVorbis, "갈래가 하나면 OGG 그대로")
	var multi: AudioStream = SoundVariants.build(SoundVariants.variant_paths(dir, "hit_flesh", 3), 1.08)
	var randomizer: AudioStreamRandomizer = multi as AudioStreamRandomizer
	_check(randomizer != null, "갈래가 둘 이상이면 AudioStreamRandomizer")
	if randomizer != null:
		_check(randomizer.streams_count == 3, "갈래 수 3: %d" % randomizer.streams_count)
		_check(randomizer.playback_mode == AudioStreamRandomizer.PLAYBACK_RANDOM_NO_REPEATS, "같은 갈래를 연달아 고르지 않음")
		_check(is_equal_approx(randomizer.random_pitch, 1.08), "높낮이 폭 1.08")
		_check(is_zero_approx(randomizer.random_volume_offset_db), "음량 오프셋 0")
		var longest: float = SoundVariants.longest(multi)
		_check(longest > 0.0, "longest는 0보다 큼: %f" % longest)
		var expected: float = 0.0
		for index: int in range(randomizer.streams_count):
			expected = maxf(expected, randomizer.get_stream(index).get_length())
		_check(is_equal_approx(longest, expected), "longest는 갈래 중 가장 긴 길이")
	_check(is_equal_approx(SoundVariants.longest(single), single.get_length()), "OGG의 longest는 그 길이")


## seam 2: 모든 cue의 파일, 길이, 반복, 버스, 갈래.
func _test_cue_table() -> void:
	for cue: StringName in CombatSounds.CUES:
		var player: AudioStreamPlayer = sounds.player(cue)
		_check(player != null, "cue 플레이어 있음: %s" % cue)
		if player == null:
			continue
		var varied: bool = cue in VARIANT_CUES
		_check(varied == (int(CombatSounds.CUES[cue].get("variants", 1)) > 1), "갈래 cue 목록: %s" % cue)
		var stream: AudioStreamOggVorbis = player.stream as AudioStreamOggVorbis
		if varied:
			_check(stream == null and player.stream is AudioStreamRandomizer, "갈래 cue는 Randomizer: %s" % cue)
			_test_variant_stream(cue, player.stream as AudioStreamRandomizer, 1.08)
		_check(player.bus == GameSettings.BUS_SFX, "SFX 버스: %s" % cue)
		_check(not player.autoplay, "자동 재생 없음: %s" % cue)
		if varied:
			_check(SoundVariants.longest(player.stream) < MAX_SHORT_SECONDS, "짧음: %s" % cue)
			continue
		_check(stream != null and stream.get_length() > 0.0, "OGG로 열림: %s" % cue)
		if String(cue).begins_with("ambient_"):
			_check(stream.loop and stream.get_length() >= 4.0, "환경음은 4초 이상 반복: %s" % cue)
		elif stream != null:
			_check(not stream.loop and stream.get_length() < float(LONG_CUES.get(cue, MAX_SHORT_SECONDS)), "짧고 반복 없음: %s" % cue)
	_check(sounds.player(&"hit_flesh").max_polyphony == 4, "타격음 동시 4개")
	_check(AudioServer.get_bus_index(GameSettings.BUS_SFX) >= 0, "SFX 버스가 있음")
	_check(AudioServer.get_bus_send(AudioServer.get_bus_index(GameSettings.BUS_UI)) == GameSettings.BUS_SFX,
		"UI 버스는 SFX로 나감")


## seam 4(#633): 적 턴 4배속에서 자주 나는 소리를 건너뛰는 규칙표.
func _test_fast_skips() -> void:
	var inside: float = CombatSounds.FAST_MIN_INTERVAL * 0.5
	var outside: float = CombatSounds.FAST_MIN_INTERVAL
	for cue: StringName in [&"step_dirt", &"hit_flesh", &"miss", &"jump", &"land"]:
		_check(CombatSounds.fast_skips(cue, inside, 4.0), "4배속 간격 안의 갈래 cue는 건너뜀: %s" % cue)
		_check(not CombatSounds.fast_skips(cue, outside, 4.0), "4배속 간격 뒤의 갈래 cue는 남: %s" % cue)
		_check(not CombatSounds.fast_skips(cue, inside, 1.0), "1배속은 건너뛰지 않음: %s" % cue)
		_check(not CombatSounds.fast_skips(cue, INF, 4.0), "처음 나는 cue는 건너뛰지 않음: %s" % cue)
	for cue: StringName in [&"turn_enemy", &"turn_ally", &"downed", &"heal", &"shield", &"shout", &"critical"]:
		_check(not CombatSounds.fast_skips(cue, inside, 4.0), "신호음은 4배속에서도 남: %s" % cue)
	for cue: StringName in [&"bow_shot", &"poison_tick", &"burn_tick", &"fire_burst", &"pickup"]:
		var gap: float = CombatSounds.CUES[cue]["gap"]
		for speed: float in [1.0, 4.0]:
			_check(CombatSounds.fast_skips(cue, gap * 0.9, speed), "간격이 있는 cue는 %d배속에서도 잇달아 나지 않음: %s" % [speed, cue])
			_check(not CombatSounds.fast_skips(cue, gap, speed), "간격이 지나면 다시 남: %s" % cue)
	_check(not CombatSounds.fast_skips(&"no_such_cue", inside, 4.0), "없는 cue는 건너뛰지 않음")


## seam 5(#633): 실제 play()와 played 신호.
func _test_fast_play() -> void:
	var previous_scale: float = Engine.time_scale
	sounds.stop_all()
	heard.clear()
	Engine.time_scale = 4.0
	sounds.play(&"step_dirt")
	sounds.play(&"step_dirt")
	sounds.play(&"step_stone")
	sounds.play(&"turn_enemy")
	sounds.play(&"turn_enemy")
	_expect("4배속: 같은 갈래 cue는 한 번, 다른 cue와 신호음은 그대로",
		[&"step_dirt", &"step_stone", &"turn_enemy", &"turn_enemy"])
	Engine.time_scale = 1.0
	sounds.stop_all()
	sounds.play(&"step_dirt")
	sounds.play(&"step_dirt")
	_expect("1배속: 같은 갈래 cue도 모두 남", [&"step_dirt", &"step_dirt"])
	Engine.time_scale = previous_scale
	sounds.stop_all()


## seam 3: UI cue. 갈래와 높낮이 흔들기가 없어 같은 입력은 늘 같은 소리다.
func _test_ui_cue_table() -> void:
	# UiSounds.MAX_POLYPHONY는 스크립트 상수라 상수 표로 읽는다(없으면 null이라 검사가 실패한다).
	var ui_polyphony: Variant = ui_sounds.get_script().get_script_constant_map().get("MAX_POLYPHONY")
	_check(ui_polyphony is int and ui_polyphony >= 1 and ui_polyphony <= 4,
		"UI 동시 재생 상한은 1~4: %s" % [ui_polyphony])
	for cue: StringName in ui_sounds.CUES:
		var player: AudioStreamPlayer = ui_sounds.player(cue)
		_check(player != null and player.bus == GameSettings.BUS_UI and not player.autoplay
			and SoundVariants.longest(player.stream) < MAX_SHORT_SECONDS,
			"UI cue는 UI 버스의 짧은 소리: %s" % cue)
		_check(player != null and player.max_polyphony == ui_polyphony,
			"UI cue는 같은 소리 동시 재생 상한을 가짐: %s" % cue)
		_check(player != null and player.stream is AudioStreamOggVorbis and is_equal_approx(player.pitch_scale, 1.0),
			"UI cue는 OGG 하나를 높낮이 그대로 냄: %s" % cue)


## 갈래 스트림 하나: 갈래 2~4개, 모두 반복 없는 OGG, 높낮이 폭 pitch(±5~10% 안), 첫 갈래는 원본 파일.
func _test_variant_stream(cue: StringName, randomizer: AudioStreamRandomizer, pitch: float) -> void:
	if randomizer == null:
		return
	_check(randomizer.streams_count >= 2 and randomizer.streams_count <= 4, "갈래 2~4개: %s" % cue)
	_check(is_equal_approx(randomizer.random_pitch, pitch), "높낮이 폭 %.2f: %s" % [pitch, cue])
	_check(randomizer.random_pitch >= 1.0526 and randomizer.random_pitch <= 1.10, "높낮이 ±5~10%%: %s" % cue)
	_check(randomizer.playback_mode == AudioStreamRandomizer.PLAYBACK_RANDOM_NO_REPEATS, "반복 없이 고름: %s" % cue)
	for index: int in range(randomizer.streams_count):
		var variant: AudioStreamOggVorbis = randomizer.get_stream(index) as AudioStreamOggVorbis
		_check(variant != null and variant.get_length() > 0.0 and not variant.loop, "갈래 %d는 반복 없는 OGG: %s" % [index, cue])
	var first: AudioStreamOggVorbis = randomizer.get_stream(0) as AudioStreamOggVorbis
	var file: String = "%s.ogg" % cue
	_check(first != null and first.resource_path.get_file() == file, "첫 갈래는 원본 %s" % file)


## 재질 분류.
func _test_material_cues() -> void:
	_check(CombatSounds.hit_cue(units[2]) == &"hit_flesh", "야만인은 살")
	var robot: CombatUnit = (load("res://scenes/combat/unit.tscn") as PackedScene).instantiate() as CombatUnit
	for kind: CombatUnit.Kind in [CombatUnit.Kind.SCRAP_ROBOT_1000, CombatUnit.Kind.SCRAP_ROBOT_2000,
			CombatUnit.Kind.SCRAP_ROBOT_3000]:
		robot.kind = kind
		_check(CombatSounds.hit_cue(robot) == &"hit_metal", "고철로봇은 금속: %d" % kind)
	robot.kind = CombatUnit.Kind.SPIDERLING
	_check(CombatSounds.hit_cue(robot) == &"hit_flesh", "거미는 살")
	robot.free()
	_check(CombatSounds.hit_cue(CombatGrid.Prop.new(Vector2i.ZERO, "crate")) == &"hit_wood", "상자는 나무")
	_check(CombatSounds.hit_cue(CombatGrid.Prop.new(Vector2i.ZERO, "rock")) == &"hit_stone", "바위는 돌")


## 지형 판정.
func _test_ground_cues() -> void:
	var grid: CombatGrid = CombatGrid.new()
	var stage: CombatStage = CombatStage.new()
	stage.stone_cells = [Vector2i(2, 2)]
	grid.water_cells = [Vector2i(1, 1)]
	_check(CombatSounds.step_cue(grid, stage, Vector2i(1, 1)) == &"step_water", "물 칸은 물 발소리")
	_check(CombatSounds.step_cue(grid, stage, Vector2i(2, 2)) == &"step_stone", "돌 칸은 돌 발소리")
	_check(CombatSounds.step_cue(grid, stage, Vector2i(3, 3)) == &"step_dirt", "그 밖은 흙 발소리")
	_check(CombatSounds.step_cue(grid, null, Vector2i(2, 2)) == &"step_dirt", "스테이지가 없으면 흙")
	_check(CombatSounds.ambient_cue(grid) == &"ambient_water", "물 칸이 있으면 물 환경음")
	grid.water_cells = []
	_check(CombatSounds.ambient_cue(grid) == &"ambient_wind", "물 칸이 없으면 바람 환경음")


## seam 4(기존): 실제 전투 장면의 사건 연결.
func _test_battle_events() -> void:
	_check(not sounds.is_ambient_playing(), "전투를 시작하기 전에는 환경음이 없음")
	battle.call("start_battle")
	_check(sounds.is_ambient_playing(), "전투를 시작하면 환경음이 재생됨")
	_check(heard.size() == 2 and String(heard[0]).begins_with("ambient_")
		and heard[1] == (&"turn_ally" if turns.current_unit.is_ally else &"turn_enemy"),
		"전투 시작: 환경음과 첫 턴 신호 (%s)" % [heard])
	heard.clear()
	# 진영이 바뀔 때만 턴 신호를 낸다.
	var ally: CombatUnit = units[0]
	var enemy: CombatUnit = units[2]
	sounds.start_ambient(actions.grid)
	heard.clear()
	turns.turn_started.emit(ally)
	turns.turn_started.emit(units[1])
	turns.turn_started.emit(enemy)
	turns.turn_started.emit(units[3])
	turns.turn_started.emit(ally)
	_expect("턴 신호는 진영이 바뀔 때만", [&"turn_ally", &"turn_enemy", &"turn_ally"])
	# 피해와 재질.
	actions.damaged.emit(enemy)
	actions.damaged.emit(actions.create_prop(Vector2i(0, 0), "crate"))
	actions.damaged.emit(CombatGrid.Prop.new(Vector2i(1, 1), "rock"))
	_expect("피해 재질", [&"hit_flesh", &"hit_wood", &"hit_stone"])
	# 빗나감과 치명타.
	actions.struck.emit(ally, enemy, enemy.cell, false)
	_expect("빗나감", [&"miss"])
	actions.struck.emit(ally, enemy, enemy.cell, true)
	_expect("명중 섬광만으로는 소리가 나지 않음", [])
	actions.critical_hit.emit(enemy)
	_expect("명중 절대성공이면 치명타 소리가 남", [&"critical"])
	# 회복, 방어막, 함성, 전투 불능.
	actions.healed.emit(ally, 3)
	actions.self_used.emit(ally, "holy_veil")
	actions.self_used.emit(ally, "battle_cry")
	actions.self_used.emit(ally, "stealth")
	_expect("회복·방어막·함성(은신은 없음)", [&"heal", &"shield", &"shout"])
	# 동작·반응 확인.
	for action: String in ["shove", "whistle", "oil_throw", "pick_up", "attack"]:
		actions.acted.emit(ally, action)
	actions.acted.emit(ally, "pick_up")
	_expect("밀치기·기름병·줍기(잇달아 주우면 한 번, 나머지 동작은 없음)", [&"shove", &"bottle_oil", &"pickup"])
	await create_timer(CombatPresentation.duration(ally.swing_time(0, ally.swing_strike_frame())) + 0.1).timeout
	_expect("효시는 화살을 놓는 순간에 남", [&"whistle_arrow"])
	(battle.get("presentation") as CombatPresentation).call("_on_reaction_requested", "counter", "")
	_expect("반응 확인", [&"reaction_alert"])
	sounds.play_boss_intro(enemy)
	turns.turn_started.emit(enemy)
	turns.turn_started.emit(ally)
	_expect("보스 등장 소리가 첫 턴 신호를 대신하고, 진영이 바뀌면 다시 턴 신호", [&"boss_intro", &"turn_ally"])
	# 화상·독 틱은 때린 소리 대신 제 소리만 낸다.
	enemy.hit_points = 30
	enemy.status_effects.clear()
	actions.apply_status(ally, enemy, "burn")
	actions.status_clock.on_turn_started(enemy)
	_expect("화상 틱", [&"burn_tick"])
	enemy.status_effects.clear()
	actions.apply_status(ally, enemy, "poison")
	actions.dice = ScriptedDice.new([1], [20])
	actions.status_clock.on_turn_started(enemy)
	actions.dice = CombatDice.new()
	_expect("독 틱", [&"poison_tick"])
	_check(actions.resolution.ticking.is_empty(), "틱이 끝나면 다음 피해는 틱으로 듣지 않음")
	enemy.status_effects.clear()
	# 방어막이 다 막으면 때린 소리 대신 막은 소리, HP까지 닿으면 때린 소리다. 틱은 막아도 제 소리다.
	enemy.shield_points = 5
	actions.resolution.damage(enemy, 3)
	_expect("방어막이 다 막음", [&"shield_block"])
	_check(not actions.resolution.shielded, "막은 뒤의 다음 피해는 막은 소리로 듣지 않음")
	actions.damaged.emit(CombatGrid.Prop.new(Vector2i(1, 1), "rock"))
	_expect("막은 뒤에 때린 바위", [&"hit_stone"])
	actions.resolution.damage(enemy, 3)
	_expect("방어막을 넘어 HP가 줆", [&"hit_flesh"])
	enemy.shield_points = 5
	actions.apply_status(ally, enemy, "burn")
	(sounds.get("_last_played_usec") as Dictionary).erase(&"burn_tick")
	actions.status_clock.on_turn_started(enemy)
	_expect("방어막이 막은 화상 틱", [&"burn_tick"])
	enemy.shield_points = 0
	enemy.status_effects.clear()
	# 폭죽 화살이 기름에 불을 붙여도 불길 소리는 한 번이다.
	actions.acted.emit(ally, "firework_arrow")
	actions.oil_ignited.emit([enemy.cell] as Array[Vector2i])
	_expect("불길", [&"fire_burst"])
	# 부서지면 때린 소리 대신 부서지는 소리만 난다. 바위벽은 세울 때와 무너질 때 난다.
	var prop_cell: Vector2i = actions.grid.empty_bordering_cells(ally.cell)[0]
	var crate: CombatGrid.Prop = actions.create_prop(prop_cell, "crate")
	crate.hit_points = 1
	ScriptedDice.arrange_turns(turns, units, [ally])
	ally.action_left = 1
	heard.clear()
	_check(await actions.attack_prop(ally, crate), "상자를 부숨")
	_expect("상자 부서짐", [&"crate_break"])
	actions.floor_loot.clear()
	actions.props.remove(actions.props.place_wall(ally, prop_cell))
	_expect("바위벽 세우기와 무너짐", [&"wall_rise", &"rock_break"])
	# 이동·점프.
	var presentation: CombatPresentation = battle.get("presentation") as CombatPresentation
	var cell: Vector2i = ally.cell
	await presentation.animate_movement(ally, cell)
	_expect("이동 한 칸의 발소리", [CombatSounds.step_cue(actions.grid, battle.stages[0], cell)])
	await presentation.animate_jump(ally, cell)
	_expect("점프와 착지", [&"jump", &"land"])
	# 이어하기 재실행에서는 아무 소리도 나지 않는다.
	battle.set("_replay_actions", 5)
	actions.damaged.emit(enemy)
	actions.struck.emit(ally, enemy, enemy.cell, false)
	actions.healed.emit(ally, 1)
	actions.self_used.emit(ally, "holy_veil")
	actions.critical_hit.emit(enemy)
	actions.acted.emit(ally, "shove")
	actions.acted.emit(ally, "firework_arrow")
	actions.oil_ignited.emit([ally.cell] as Array[Vector2i])
	actions.prop_impacted.emit(ally.cell, true)
	presentation.call("_on_reaction_requested", "counter", "")
	await presentation.animate_movement(ally, cell)
	_expect("재실행은 무음", [])
	battle.set("_replay_actions", 0)
	# 전투 불능, 전투 종료.
	var living: Array[CombatUnit] = []
	for unit: CombatUnit in units:
		if not unit.is_ally and unit.hit_points > 0:
			living.append(unit)
	for unit: CombatUnit in living:
		actions.incapacitate(unit)
	_check(heard.count(&"downed") == living.size() and not living.is_empty(),
		"전투 불능마다 소리: %s" % [heard])
	heard.clear()
	# 행동이 끝나면 changed가 나가 환경음을 멈춘다(_finish).
	actions.changed.emit()
	await process_frame
	_check(actions.is_over() and not sounds.is_ambient_playing(), "전투가 끝나면 환경음이 멈춤")


## UI 소리 연결.
func _test_ui_sounds() -> void:
	var uiheard: Array[StringName] = []
	ui_sounds.played.connect(func(cue: StringName) -> void: uiheard.append(cue))
	var button: Button = Button.new()
	root.add_child(button)
	button.mouse_entered.emit()
	_check(uiheard.is_empty(), "버튼에 마우스를 올려도 소리 없음: %s" % [uiheard])
	button.pressed.emit()
	_check(uiheard == [&"ui_click"], "버튼 클릭: %s" % [uiheard])
	var click_player: AudioStreamPlayer = ui_sounds.player(&"ui_click")
	var click_stream: AudioStream = click_player.stream
	for press: int in range(3):
		button.pressed.emit()
		_check(click_player.stream == click_stream and is_equal_approx(click_player.pitch_scale, 1.0),
			"거듭 눌러도 같은 소리와 높낮이: %d번째" % [press + 2])
	uiheard.clear()
	button.set_meta(&"press_cue", &"coins")
	button.pressed.emit()
	_check(uiheard == [&"coins"], "골드 버튼은 클릭 대신 동전 소리만: %s" % [uiheard])
	uiheard.clear()
	button.disabled = true
	button.mouse_entered.emit()
	_check(uiheard.is_empty(), "사용 불가 버튼에 올려도 소리 없음: %s" % [uiheard])
	var click: InputEventMouseButton = InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	button.gui_input.emit(click)
	_check(uiheard == [&"ui_disabled"], "사용 불가 버튼 클릭: %s" % [uiheard])
	uiheard.clear()
	button.disabled = false
	button.grab_focus()
	_check(uiheard.is_empty(), "포커스 이동은 소리 없음: %s" % [uiheard])
	var cancel: InputEventAction = InputEventAction.new()
	cancel.action = &"ui_cancel"
	cancel.pressed = true
	Input.parse_input_event(cancel)
	await process_frame
	_check(uiheard == [&"ui_cancel"], "ui_cancel 입력: %s" % [uiheard])
	# 설정 화면처럼 앞선 노드가 _input에서 Esc를 소비해도 취소음이 난다(PR #644 리뷰).
	uiheard.clear()
	var consumer_script: GDScript = GDScript.new()
	consumer_script.source_code = "extends Node\nvar consumed: int = 0\nfunc _input(event: InputEvent) -> void:\n\tif event.is_action_pressed(\"ui_cancel\"):\n\t\tconsumed += 1\n\t\tget_viewport().set_input_as_handled()\n"
	consumer_script.reload()
	var consumer: Node = consumer_script.new()
	root.add_child(consumer)
	Input.parse_input_event(cancel)
	await process_frame
	_check(consumer.get("consumed") == 1 and uiheard == [&"ui_cancel"],
		"Esc를 소비하는 화면이 있어도 ui_cancel 소리: %s" % [uiheard])
	consumer.queue_free()
	# 일시정지 메뉴가 get_tree().paused를 쓰므로 UiSounds는 멈추지 않아야 한다(상수 확인, 청취는 사람이 한다).
	_check(ui_sounds.process_mode == Node.PROCESS_MODE_ALWAYS, "UiSounds는 일시정지 중에도 돈다: %s" % [ui_sounds.process_mode])
	button.queue_free()
