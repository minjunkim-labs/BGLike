extends Node2D
## 전투 화면과 3막 진행. 적 묶음은 이니셔티브 순서대로 실행한다.

const ENEMY_PAUSE_TIME: float = 0.35
## 적 한 명의 턴이 화면에 머무는 가장 짧은 시간(기본 초). 할 수 있는 일이 없던 적도 이만큼은 보인다.
const ENEMY_TURN_MIN_TIME: float = 1.05
## 아무것도 못 한 까닭을 머리 위에 띄우는 시간(기본 초).
const IDLE_NOTE_TIME: float = 0.7
## 적 턴에 Space를 누르고 있는 동안의 시간 배율. 규칙이 아니라 표시 속도다.
const ENEMY_FAST_SPEED: float = 4.0
## 마지막 적 처치 슬로우모션 길이(실제 초, #799). 일시정지 메뉴를 열면 함께 멈춘다.
const LAST_KILL_SLOWMO_DURATION: float = 1.0
## 한 프레임 지연으로 슬로우모션 전체가 건너뛰어지지 않도록 한 프레임에 줄이는 최대 실제 시간(초, #799).
const LAST_KILL_SLOWMO_MAX_STEP: float = 0.1
## 마지막 적 처치 슬로우모션 배율(#799). 적 턴 4배속보다 우선해 0.2배속으로 고정한다.
const LAST_KILL_SLOWMO_SCALE: float = 0.2
## 마지막 적 처치 시 전투 불능(사라짐) 애니메이션이 끝난 뒤 승리 화면을 띄우기 전 기다리는 게임 시간(초, #728).
const VICTORY_DELAY: float = 0.4
## 승리할 때 남은 아군이 뛰는 높이(논리 px)와 오르내림 한쪽 게임 시간(초, #1044).
const VICTORY_HOP_HEIGHT: float = 6.0
const VICTORY_HOP_TIME: float = 0.12
## 보스 등장 때 보스를 비추고 이름표를 띄워 두는 시간(게임 초, #1044).
const BOSS_INTRO_HOLD: float = 1.2

## 자동 저장을 마친 뒤. 검사가 저장한 순간의 상태를 비교한다.
signal autosaved
## 화면 전체 갱신(_update_turn_ui)을 한 번 마칠 때마다. 검사와 프레임 측정이 갱신 횟수를 센다.
signal turn_ui_updated

@export var stages: Array[CombatStage] = []
## 파티 명단. `_ready()`가 이 순서대로 아군 노드를 만든다. 스테이지의 `ally_cells`도 이 순서다.
## 새 게임은 타이틀이 고른 파티를, 이어하기는 configure_restore()가 저장의 파티를 장면을 트리에 넣기 전에 넣는다(#704).
@export var party_kinds: Array[CombatUnit.Kind] = [CombatUnit.Kind.WARRIOR, CombatUnit.Kind.ARCHER]

var progress: CombatActProgress
## 지금 전투의 스테이지 데이터. 첫 판용 1-1이면 상자와 적을 바꾼 것이다(#900).
var _stage: CombatStage
## 처음 열 스테이지 번호(0부터). 장면을 트리에 넣기 전에 configure_new_run()으로 정한다.
var start_stage: int = 0
## 첫 전투 전에 유니크 장비가 든 가방으로 정비를 여는지. 타이틀의 디버그 테스트 진입만 configure_new_run()으로 켠다.
var _test_loadout: bool = false
## 테스트 진입이 스테이지 대신 막 사이의 거점부터 열 때 그 시설의 id. 아니면 비어 있다.
var _test_facility: String = ""
## 거점 테스트에서 물건을 사고 굴리고 재련해 볼 만큼 주는 재화.
const TEST_GOLD: int = 500
const TEST_REFINING_STONES: int = 12
## configure_restore()가 검증한 이어하기 계획. 있으면 `_ready()`가 첫 스테이지를 만들지 않고 이 저장으로 바로 들어간다.
var _entry_plan: CombatSnapshot.SavePlan
var map_size: Vector2i
var party: Array[CombatUnit] = []

var units: Array[CombatUnit] = []
var turns: CombatTurns = CombatTurns.new()
var actions: CombatActions = CombatActions.new()
var enemy_ai: CombatEnemyAi = CombatEnemyAi.new()
var move_undo: CombatMoveUndo = CombatMoveUndo.new()
var _enemy_turn_running: bool = false
## _batch_turn_ui 안에서 요청된 화면 갱신을 끝에 한 번만 하려고 세는 값.
var _ui_batch: int = 0
var _ui_dirty: bool = false
var _enemy_shown: bool = false
## 기절해 턴을 건너뛴 유닛. 다음 차례로 넘어가기 전에 누가 왜 쉬었는지 보인다.
var _skipped_units: Array[CombatUnit] = []
## 지금 건너뛴 턴을 보이는 유닛. 발밑 칸 표시와 카메라가 이 유닛을 따라간다.
var _skip_shown: CombatUnit
var selection: CombatSelection = CombatSelection.new()
var movement_cells: Array[Vector2i] = []
var attack_reach_cells: Array[Vector2i] = []
## 닿는 칸을 보이고 있는 이동 칸. 없으면 (-1, -1)이다.
var _reach_stand: Vector2i = Vector2i(-1, -1)
## 마우스가 버튼이나 설명 위에 있는데 효시의 띠를 위해 가리킨 칸을 남겨 두었는지.
var _facing_kept: bool = false
var action_range_cells: Array[Vector2i] = []
var _last_ally: CombatUnit
var loot: CombatLoot = CombatLoot.new():
	set(value):
		loot = value
		if actions != null:
			actions.loot = value
var preparation: CombatPreparation
## 막 사이에 열린 거점 시설 화면(#1166). 닫혀 있으면 null이다.
var hub_screen: HubScreen
var _save_pending: bool = false
## `전투 포기`로 끝낸 전투인지. 쓰러진 까닭을 보이지 않는다.
var _gave_up: bool = false
var _gave_up_round: int = 0
## 진행 중인 적 턴이 시작한 순간의 상태와 그 뒤 끝낸 적 행동 수. 적 턴 중간 저장에 쓴다.
var _turn_start: Dictionary = {}
var _turn_actions: int = 0
## 이어하기가 연출 없이 다시 실행할 적 행동 수.
var _replay_actions: int = 0
## #345: 지도를 보고 명시적으로 전투를 시작한다. 적 선공도 이때까지 기다린다.
## #395: 지도 준비에서는 정비를 열지 않는다. 정비는 승리 뒤에만 연다.
var waiting_for_start: bool = true
## 발밑 칸 표시가 지금 따라가는 유닛(#623). 숨김이면 null이다. 바뀔 때만 나타남을 다시 돌린다.
var _turn_tile_unit: CombatUnit
## 마지막 적 처치 시 사라짐 애니메이션과 승리 여운을 기다리는 중인지(#728).
var _victory_waiting: bool = false
## 승리는 정해졌지만 마지막 적이 쓰러지는 그림이 아직 시작되지 않았는가.
var _victory_held: bool = false
## 마지막 적 처치 슬로우모션이 진행 중인지(#799).
var _last_kill_slowmo: bool = false
var _last_kill_slowmo_left: float = 0.0
var _victory_revision: int = 0
## 첫 전투 따라 하기 안내와 처음 만날 때 한 줄 안내(#1095).
var tutorial: CombatTutorial = CombatTutorial.new()

var hit_effects: CombatHitEffects
var sounds: CombatSounds
var presentation: CombatPresentation
@onready var map: CombatMap = $Map
@onready var camera: CombatCamera = $Camera
@onready var backdrop: CombatBackdrop = $Backdrop
@onready var hud: CombatTurnHud = $UI/TurnHud
@onready var edge_marks: CombatEdgeMarks = $UI/EdgeMarks
@onready var pause_menu: PauseMenu = $Pause/PauseMenu
@onready var dice_view: CombatDiceRollView = $UI/DiceRollView


func _ready() -> void:
	assert(stages.size() == 9, "전투 진행에는 스테이지 데이터9개가 필요합니다.")
	progress = CombatActProgress.new(stages.size())
	progress.stage_index = start_stage
	# 파티 노드를 유지해 같은 막의 HP와 스킬 횟수를 이어 간다.
	for index: int in range(party_kinds.size()):
		assert(CombatUnitDefinitions.is_playable_ally(party_kinds[index]), "파티 명단에는 아군 직업만 넣습니다.")
		var ally: CombatUnit = (preload("res://scenes/combat/unit.tscn") as PackedScene).instantiate() as CombatUnit
		ally.name = "Ally%d" % index
		ally.kind = party_kinds[index]
		# 중간 스테이지에서 시작하는 테스트 진입도 앞 스테이지를 깬 만큼 자란다. 이어하기는 저장한 성장으로 덮는다.
		ally.growth.earn(start_stage)
		$Units.add_child(ally)
		party.append(ally)
	sounds = CombatSounds.new()
	sounds.name = "Sounds"
	add_child(sounds)
	preparation = CombatPreparation.new()
	preparation.name = "Preparation"
	$UI.add_child(preparation)
	preparation.finished.connect(_finish_preparation)
	preparation.changed.connect(func() -> void: _save_pending = true)

	edge_marks.hud = hud
	hud.unit_selected.connect(_on_unit_selected)
	hud.unit_hovered.connect(_on_unit_hovered)
	hud.end_turn_requested.connect(_request_end_turn)
	hud.end_turn_confirmed.connect(_end_turn)
	hud.concentration_answered.connect(_on_concentration_answered)
	hud.action_selected.connect(_on_action_selected)
	hud.action_hovered.connect(func(action: String) -> void:
		if selection.set_hover_action(action):
			_update_turn_ui())
	hud.concentration_panel.ended.connect(_run_concentration.bind(CombatSelection.Command.Kind.END_CONCENTRATION))
	hud.concentration_panel.extended.connect(_run_concentration.bind(CombatSelection.Command.Kind.EXTEND_CONCENTRATION))
	hud.concentration_panel.hovered.connect(func(skill: String) -> void:
		if selection.set_hover_concentration(skill):
			_update_turn_ui())
	hud.reaction_selected.connect(actions.resolve_reaction)
	hud.result_confirmed.connect(_confirm_result)
	hud.start_battle_requested.connect(start_battle)
	hud.threat_toggled.connect(_toggle_threat)
	hud.aim_tag.keep_clear = _actor_on_screen
	hud.undo_requested.connect(_undo_move)
	hud.menu_requested.connect(_open_pause_menu)
	preparation.menu_requested.connect(_open_pause_menu)
	_threat_hover_timer.name = "ThreatHoverTimer"
	_threat_hover_timer.one_shot = true
	_threat_hover_timer.ignore_time_scale = true
	_threat_hover_timer.timeout.connect(_show_threat_hover)
	add_child(_threat_hover_timer)
	pause_menu.give_up_confirmed.connect(_give_up)
	actions.changed.connect(_on_actions_changed)
	actions.logged.connect(hud.add_log)
	hit_effects = CombatHitEffects.new()
	hit_effects.name = "HitEffects"
	hit_effects.z_index = 5
	add_child(hit_effects)
	presentation = CombatPresentation.new()
	presentation.name = "Presentation"
	add_child(presentation)
	var presentation_callbacks: CombatPresentation.HostCallbacks = CombatPresentation.HostCallbacks.new()
	presentation_callbacks.is_replaying = _replaying
	presentation_callbacks.is_waiting_for_start = func() -> bool: return waiting_for_start
	presentation_callbacks.get_units = func() -> Array[CombatUnit]: return units
	presentation_callbacks.get_stage = func() -> CombatStage: return _stage
	presentation_callbacks.show_enemy_action = _show_enemy_action
	presentation_callbacks.follow_turn_tile = _follow_turn_tile
	presentation_callbacks.camera_shift = _camera_shift
	presentation_callbacks.edge_mark_rects = edge_marks.mark_rects
	presentation_callbacks.shake_offset = func() -> Vector2: return camera.applied_shake
	presentation_callbacks.on_victory_downed = _on_victory_downed
	presentation.bind(actions, turns, map, hud, dice_view, sounds, hit_effects, presentation_callbacks)
	actions.reaction_requested.connect(_on_reaction_requested)
	# UI 밖(검사 스크립트 등)에서 반응을 결정해도 열린 반응 창을 닫는다. 이미 닫혔으면 아무 일도 없다.
	actions.reaction_decided.connect(func(_use_reaction: bool) -> void:
		hud.hide_reaction()
		tutorial.reaction_closed())
	hud.grid = actions.grid
	hud.grounds = actions.grounds
	tutorial.name = "Tutorial"
	add_child(tutorial)
	tutorial.bind(turns, actions, selection, map, hud, dice_view, _ally_input_open,
		func() -> bool: return waiting_for_start and not _is_screen_open())
	tutorial.skipped.connect(_update_turn_ui)
	tutorial.switched.connect(func() -> void:
		camera.follow_again()
		_update_turn_ui())
	turns.changed.connect(_on_turn_changed)
	turns.turn_skipped.connect(_on_turn_skipped)
	turns.order_rotated.connect(hud.prepare_order_rotation)
	if _entry_plan != null:
		var plan: CombatSnapshot.SavePlan = _entry_plan
		_entry_plan = null
		_apply_save_plan(plan)
		# 새 스테이지 진입과 같이 전투 준비 화면이면 `전투 시작`에 포커스를 둔다.
		if waiting_for_start and not _is_screen_open():
			hud.focus_start_battle()
	else:
		_start_stage(true)
		# 다른 화면을 먼저 여는 시험용 진입에서는 가려진 전투의 막 시작 소리를 내지 않는다.
		if _test_loadout or not _test_facility.is_empty():
			sounds.stop_all()
		if not _test_facility.is_empty():
			_open_test_facility()
		elif _test_loadout:
			_open_test_loadout()


## 첫 진입을 새 런(start_index 스테이지의 전투 준비)으로 정한다. 장면을 트리에 넣기 전(`_ready()` 전)에 부른다.
## test_loadout이면 유니크 장비를 가방에 넣고 정비부터 연다.
## test_facility가 있으면 이 스테이지의 막에 들어오기 전의 거점으로 그 시설을 먼저 연다. 막의 첫 스테이지에만 쓴다.
func configure_new_run(start_index: int = 0, test_loadout: bool = false, test_facility: String = "") -> void:
	assert(not is_node_ready(), "첫 진입은 장면을 트리에 넣기 전에 정합니다.")
	start_stage = start_index
	_test_loadout = test_loadout
	_test_facility = test_facility
	_entry_plan = null


## 첫 진입을 저장 복원으로 정한다. 값은 GameSave.read()의 sections를 그대로 받는다. 장면을 트리에 넣기 전에 부른다.
## 저장이 맞지 않으면 아무것도 정하지 않고 false다. 그때 호출자는 이 장면을 트리에 넣지 않고 버린다.
## 맞으면 `_ready()`가 1-1을 만들지 않고 저장한 스테이지를 바로 복원한다 (docs/adr/0003).
## 전투 칸 검증이 party_kinds로 유닛 명단을 대조하므로 저장의 `party`로 파티 명단을 먼저 정한다(#704).
func configure_restore(sections: Variant) -> bool:
	assert(not is_node_ready(), "첫 진입은 장면을 트리에 넣기 전에 정합니다.")
	var saved_party: Variant = sections.get("party") if sections is Dictionary else null
	if not CombatUnitDefinitions.is_valid_party(saved_party):
		push_warning("저장한 파티를 읽을 수 없음")  # NO_TRANSLATE: push_warning 디버그 문구
		return false
	var previous: Array[CombatUnit.Kind] = party_kinds
	party_kinds = []
	party_kinds.assign(saved_party)
	var plan: CombatSnapshot.SavePlan = CombatSnapshot.parse_save(sections, stages.size(), _stage_meta, loot)
	if not plan.valid:
		party_kinds = previous
		push_warning(plan.error_message)
		return false
	_entry_plan = plan
	return true


func _on_victory_downed(unit: CombatUnit, shown: bool) -> void:
	if (not is_processing() or (_victory_waiting and not _victory_held) or unit.is_ally
			or not actions.is_over() or not actions.is_victory()):
		return
	# 쓰러지는 그림을 기다리는 동안에도 결과 창과 입력은 막는다.
	_victory_waiting = true
	_victory_held = not shown
	if shown:
		_begin_victory_wait(unit)


## 반사신경 키보드·컨트롤러 선택 후보 인덱스(#824). -1이면 미선택.
var _reflex_index: int = -1


## 반응 확인 창을 띄운다. 반사신경이면 후보 칸을 맵에 보인다.
func _on_reaction_requested(kind: String, prompt: String) -> void:
	_reflex_index = -1
	camera.drop_press()
	hud.show_reaction(kind, prompt, actions.pending_cells, actions.pending_reactor, actions.pending_target)
	tutorial.reaction_opened()
	if kind == "reflex":
		_update_turn_ui()


func _on_reflex_selected(cell: Vector2i) -> void:
	actions.resolve_reflex(cell)
	_update_turn_ui()


## 후보 칸에 올린 칸으로 가는 경로를 미리 보인다. 벗어나면 후보 칸만 보인다.
func _on_reflex_previewed(cell: Vector2i) -> void:
	if actions.pending_kind != "reflex" or actions.pending_reactor == null:
		return
	var path: Array[Vector2i] = []
	if cell != Vector2i(-1, -1):
		path.append(cell)
	map.show_movement(actions.pending_cells, [], path, actions.pending_reactor.cell, [], [],
		actions.pending_reactor)


func _exit_tree() -> void:
	_cancel_victory_wait()
	if sounds != null:
		sounds.stop_ambient()
	actions.movement_animation = Callable()
	actions.jump_animation = Callable()
	actions.attack_animation = Callable()
	actions.bash_animation = Callable()
	actions.counter_animation = Callable()
	actions.cell_attack_animation = Callable()
	actions.prop_animation = Callable()
	actions.wave_animation = Callable()
	actions.roll_animation = Callable()
	Engine.time_scale = 1.0


func _start_stage(restore_act: bool) -> void:
	waiting_for_start = true
	_gave_up = false
	sounds.stop_ambient()
	_replay_actions = 0
	actions.replay_answers.clear()
	for unit: CombatUnit in party:
		unit.begin_stage(restore_act)
	# 1-1을 이긴 적이 없으면 첫 판용 배치로 연다(#900). 자동 저장이 꺼진 검사·테스트 진입은 늘 지금 배치다.
	progress.first_layout = _is_first_stage() and GameSave.autosave and not GameSettings.first_stage_won()
	var stage: CombatStage = _build_stage()
	for index: int in range(party.size()):
		party[index].cell = stage.ally_cells[index]
		party[index].facing_left = false
	var dice: CombatDice = CombatDice.new()
	dice.randomize()
	var living: Array[CombatUnit] = []
	for unit: CombatUnit in units:
		if unit.hit_points > 0:
			living.append(unit)
	_last_ally = living[0]
	turns.start(living, dice)
	for cell: Vector2i in stage.crate_cells:
		var prop: CombatGrid.Prop = actions.create_prop(cell, "crate")
		assert(prop != null, "나무 상자 시작 칸이 유효하지 않습니다: %s %s" % [stage.resource_path, cell])
	for cell: Vector2i in stage.rock_cells:
		var prop: CombatGrid.Prop = actions.create_prop(cell, "rock")
		assert(prop != null, "바위 시작 칸이 유효하지 않습니다: %s %s" % [stage.resource_path, cell])
	_update_turn_ui()
	hud.focus_start_battle()
	# 첫 전투 안내가 화면을 어둡게 하고 누를 곳을 짚는 동안에는 겹치지 않게 띄우지 않는다.
	if progress.starts_act() and tutorial.current_step().is_empty():
		hud.act_card.play(progress.act_number())
		sounds.play(&"act_start")


## 유니크를 모두 지금 막의 수치로 굴려 가방에 넣고 정비를 연다. 마치면 `_finish_preparation()`이 이 스테이지를 새로 시작한다.
func _open_test_loadout() -> void:
	var dice: CombatDice = CombatDice.new()
	dice.randomize()
	for item: Dictionary in loot.roll_uniques(dice, progress.act_number()):
		loot.earn_item(item)
	# 뒤에 가려진 `전투 시작` 버튼으로 방향키 포커스가 넘어가지 않게 한다.
	hud.hide()
	preparation.open_before_battle(loot, party)
	ScreenGuide.open_on(preparation, TutorialContent.PREPARATION)


## 앞 막을 막 깬 것처럼 일반 장비를 끼고 재화를 가진 채 거점 시설을 연다(기획자 플레이 피드백 9번).
## 유니크는 넣지 않는다. 이미 얻은 유니크는 시설이 내놓지 않아 그 칸을 볼 수 없다.
func _open_test_facility() -> void:
	var dice: CombatDice = actions.dice
	var act: int = progress.act_number() - 1
	for unit: CombatUnit in party:
		var wearer: Array[CombatUnit] = [unit]
		for kind: String in ["weapon", "armor"]:
			var item: Dictionary = loot.roll_normal(kind, dice, act, wearer)
			# 앞 막에서 받은 강화를 이 장비에 필요한 주사위에 쓴 것으로 본다.
			var check: CombatLoot.WearCheck = loot.wear_check(unit, item)
			while unit.get_ability_sides(check.ability) < check.needed_sides and unit.upgrade_die(check.ability):
				pass
			loot.receive(unit, item)
			loot.earn_item(loot.roll_normal(kind, dice, act, wearer))
		loot.earn_item(loot.roll_normal("potion", dice, act, party))
	loot.earn_gold(TEST_GOLD)
	loot.refining_stones = TEST_REFINING_STONES
	progress.facilities.append(_test_facility)
	_open_hub(_test_facility)


func start_battle() -> void:
	if not waiting_for_start or _is_screen_open():
		return
	# 시작 전 정비 화면에서 장비가 바뀌면 최대 이동이 달라진다. 아직 아무 행동도 없었으므로 다시 채운다(3-3).
	for unit: CombatUnit in party:
		unit.refill_turn_resources()
	# 시작 전에 붙어 선 전사와 아군은 이미 켜진 상태로 기록해, 시작할 때 팔랑크스 팝업을 띄우지 않는다.
	presentation.refresh_phalanx()
	waiting_for_start = false
	tutorial.battle_started()
	_save_pending = true
	get_viewport().gui_release_focus()
	sounds.start_ambient(actions.grid)
	# 보스가 있으면 보스 등장 소리가 첫 턴 신호를 대신한다.
	if _boss_to_introduce() == null:
		presentation.on_turn_started(turns.current_unit)
	actions.apply_battle_start_effects()
	_update_turn_ui()
	_show_boss_intro()


func _is_first_stage() -> bool:
	return progress.act_number() == 1 and progress.stage_in_act() == 1


## 지금 스테이지의 지도와 처음 배치의 적을 새로 만든다. 아군 상태와 턴 순서는 건드리지 않는다.
func _build_stage() -> CombatStage:
	_cancel_victory_wait()
	progress.begin_stage()
	_threat_cache.clear()
	_stage = _stage_data(progress.stage_index, progress.first_layout)
	var stage: CombatStage = _stage
	assert(stage != null, "스테이지 데이터가 비어 있습니다: %d" % (progress.stage_index + 1))
	assert(stage.ally_cells.size() == party.size(),
		"아군 시작 칸 수가 파티 크기와 다릅니다: " + stage.resource_path)
	# 적과 아군 소환수는 스테이지마다 새로 만든다. 파티만 다음 전투로 넘어간다.
	for unit: CombatUnit in units:
		if unit not in party:
			unit.free()
	presentation.clear_feedback()
	units = party.duplicate()
	map_size = stage.map_size
	actions.grid.map_size = map_size
	actions.grid.heights = stage.heights.duplicate()
	actions.grid.pits = stage.pits.duplicate()
	actions.grid.blocked_cells = stage.get_blocked_cells()
	actions.grid.trees = stage.tree_cells()
	actions.grid.scenery_kinds = stage.scenery_cell_kinds()
	actions.grid.water_cells = stage.water_cells.duplicate()
	map.build_grid(actions.grid, stage.tile_set, stage, progress.act_number())
	backdrop.build(map, stage, progress.act_number())
	var enemies: Node = stage.enemies.instantiate()
	$Units.add_child(enemies)
	for child: Node in enemies.get_children():
		var unit: CombatUnit = child as CombatUnit
		unit.reparent($Units, false)
		units.append(unit)
	enemies.free()
	camera.frame(map, map_size)
	selection.reset()
	tutorial.begin_stage(_is_first_stage())
	hud.begin_stage(progress.act_number(), progress.stage_in_act())
	actions.loot = loot
	actions.act_number = progress.act_number()
	actions.initialize(units, turns)
	move_undo.bind(actions)
	_skipped_units.clear()
	_skip_shown = null
	return stage


## 이어하기에 필요한 전투 상태 전체. Object 없이 GameSave에 그대로 쓸 수 있는 값이다 (docs/adr/0003).
func combat_state() -> Dictionary:
	return CombatSnapshot.capture_combat(progress, waiting_for_start, actions, loot, units, turns, _last_ally)


## combat_state()로 저장한 전투로 되돌린다. 저장이 맞지 않으면 아무것도 바꾸지 않고 false다.
## 값은 GameSave.read()의 sections.combat을 그대로 받는다.
## 적 턴 중간의 저장이면 그 적 턴이 시작한 상태로 되돌리고, 다음 프레임에 끝낸 적 행동까지 연출 없이 다시 실행한다.
func restore_combat(state: Variant) -> bool:
	if not _can_restore() or not CombatSnapshot.is_valid_combat(state, stages.size(), _stage_meta, loot):
		push_warning("전투 저장을 읽을 수 없음")  # NO_TRANSLATE: push_warning 디버그 문구
		return false
	_apply_combat(state)
	return true


## 이어하기. GameSave.read()의 sections를 그대로 받는다. 거점 시설이나 정비 화면 중의 저장이면 그 화면과 단계를 다시 연다.
## 저장이 맞지 않으면 아무것도 바꾸지 않고 false다.
func restore_save(sections: Variant) -> bool:
	if not _can_restore():
		push_warning("전투 저장을 읽을 수 없음")  # NO_TRANSLATE: push_warning 디버그 문구
		return false
	var plan: CombatSnapshot.SavePlan = CombatSnapshot.parse_save(sections, stages.size(), _stage_meta, loot)
	if not plan.valid:
		push_warning(plan.error_message)
		return false
	_apply_save_plan(plan)
	return true


## 행동·적 턴·승리 연출·정비 화면 중에는 저장을 덮어 복원하지 않는다.
func _can_restore() -> bool:
	return not (actions.busy or _enemy_turn_running or _victory_waiting or _is_screen_open())


## 검증한 전투 상태를 다시 검증하지 않고 반영한다. 저장한 스테이지의 지도와 적을 새로 만든 뒤 덮는다.
## 적 턴 중간의 저장이면 그 적 턴이 시작한 상태로 되돌리고, 다음 프레임에 끝낸 적 행동까지 연출 없이 다시 실행한다.
func _apply_combat(state: Dictionary) -> void:
	progress.stage_index = state.stage
	progress.first_layout = CombatActProgress.is_first_layout(state)
	# 1-1을 지난 저장은 1-1을 이긴 증거다. 기록이 생기기 전에 이겼거나 설정 파일이 없어진 사람도 지금 배치를 받는다(#900).
	if GameSave.autosave and progress.stage_index > 0:
		GameSettings.mark_first_stage_won()
	_build_stage()
	var applied: CombatSnapshot.AppliedCombat = CombatSnapshot.apply_combat(state, progress, loot, units, actions,
		turns, _spawn_saved_enemy)
	waiting_for_start = applied.waiting_for_start
	_last_ally = applied.last_ally
	_replay_actions = applied.replay_actions
	selection.reset()
	_update_turn_ui()
	# 방금 읽은 저장과 같은 상태다. 적 턴 중간 저장을 시작 상태로 덮지 않는다.
	_save_pending = false


## parse_save()가 검증한 이어하기 계획을 반영한다. 거점 시설이나 정비 화면 중의 저장이면 그 화면과 단계를 다시 연다.
func _apply_save_plan(plan: CombatSnapshot.SavePlan) -> void:
	_apply_combat(plan.combat)
	if not plan.facility.is_empty():
		_open_hub(plan.facility, plan.facility_state)
	elif plan.open_preparation:
		_open_preparation()
	# 방금 읽은 저장과 같은 상태다.
	_save_pending = false


func _stage_data(index: int, first_layout: bool) -> CombatStage:
	return stages[index].first_layout() if first_layout else stages[index]


func _stage_meta(index: int, first_layout: bool = false) -> CombatSnapshot.StageMeta:
	return CombatSnapshot.StageMeta.from_stage(_stage_data(index, first_layout), party_kinds)


func _spawn_saved_enemy(saved: Dictionary) -> CombatUnit:
	var child: CombatUnit = (preload("res://scenes/combat/unit.tscn") as PackedScene).instantiate() as CombatUnit
	child.kind = saved.kind
	# 파티 뒤의 저장 유닛은 적 새끼 거미이거나 아군 소환수(돌멩이 요정)다.
	child.is_ally = saved.ally
	$Units.add_child(child)
	return child


func _confirm_result() -> void:
	if not actions.is_over() or actions.busy or _enemy_turn_running or _victory_waiting:
		return
	if actions.is_victory():
		# 졸업 화면의 버튼은 `타이틀로` 하나다 (#209 9번).
		if progress.graduated:
			get_tree().change_scene_to_file(PauseMenu.TITLE_SCENE)
			return
		if not _is_screen_open():
			_open_preparation()
		return
	# 결과 화면을 열 때 지우지 못했으면 한 번 더 지운다.
	_delete_ended_save()
	get_tree().change_scene_to_file(PauseMenu.TITLE_SCENE)


## 승리 뒤에 여는 전체 화면(거점 시설이나 정비)이 전투를 가리고 있는지.
func _is_screen_open() -> bool:
	return preparation.visible or hub_screen != null


func _open_preparation() -> void:
	preparation.hub_next = progress.opens_hub() and not HubFacilities.left(progress.facilities).is_empty()
	# 거점을 다녀온 뒤의 정비는 거기서 얻은 것을 끼는 자리다. 사라진 아이템은 앞의 정비에서 이미 알렸다.
	preparation.open_rewards(loot, party, progress.rewards, progress.is_final_stage(), progress.is_last_in_act(),
		0 if progress.hub_visited else actions.floor_loot.cells().size(), progress.stage_gold())
	ScreenGuide.open_on(preparation, TutorialContent.PREPARATION)
	hud.hide_result()
	_sync_music()


## 막을 깨고 정비를 마친 뒤 아직 나오지 않은 거점 시설 하나를 연다. 거점이 없는 때이거나 남은 시설이 없으면 false다(#1166).
## 전투 주사위로 정하므로 이어해도 같은 시설과 같은 진열이 나온다.
func _enter_hub() -> bool:
	var facility: String = HubFacilities.pick(progress.facilities, actions.dice) if progress.opens_hub() else ""
	if facility.is_empty():
		return false
	progress.facilities.append(facility)
	_open_hub(facility)
	_save_now()
	return true


## saved가 null이면 처음 도착한 것이고, 아니면 저장한 진행으로 이어한다.
func _open_hub(facility: String, saved: Variant = null) -> void:
	var rules: HubRules = HubFacilities.make_rules(facility)
	# 거점은 막을 깬 뒤에 열린다. 테스트 진입만 다음 막의 전투 준비에서 연다.
	rules.enter(loot, party, actions.dice, progress.act_number() - int(not _test_facility.is_empty()))
	if saved == null:
		rules.begin()
	else:
		rules.load_state(saved)
	progress.hub_visited = true
	rules.committed.connect(_save_now)
	hub_screen = HubFacilities.make_screen(facility)
	hub_screen.name = "Hub"
	hub_screen.open(rules)
	hub_screen.left.connect(_leave_hub)
	hub_screen.menu_requested.connect(_open_pause_menu)
	hud.hide_result()
	# 뒤에 가려진 전투 버튼으로 방향키 포커스가 넘어가지 않게 한다.
	hud.hide()
	$UI.add_child(hub_screen)
	ScreenGuide.open_on(hub_screen, facility)
	_sync_music()


## 거점에서 나가면 산 것과 받은 것을 낄 수 있게 정비를 한 번 더 연다. 마치면 다음 막이다.
func _leave_hub() -> void:
	hub_screen.queue_free()
	hub_screen = null
	if not _test_facility.is_empty():
		# 뒤이어 다음 막의 전투 준비로 가는 정비다. 유니크를 넣은 테스트 진입과 같은 길로 간다.
		_test_facility = ""
		preparation.open_before_battle(loot, party)
		return
	hud.show()
	_open_preparation()
	_save_now()


## 되돌릴 수 없는 거래와 굴림을 다음 프레임까지 미루지 않고 저장한다.
func _save_now() -> void:
	_save_pending = true
	if GameSave.autosave and _can_save():
		_autosave(combat_state())


## 일시정지 메뉴의 `전투 포기`(#286). 전멸과 같은 런 종료다. 적 턴·연출 중이어도 확정한 순간 결과 화면을 열며
## 저장을 지우므로 강제 종료로 되돌릴 수 없다(#220 3번, #1164).
func _give_up() -> void:
	_gave_up = true
	# 아군을 순서에서 빼면 라운드가 넘어갈 수 있어 먼저 적는다.
	_gave_up_round = turns.round_number
	actions.give_up()


## 전멸한 파티와 쓰러진 까닭(패배 화면). 앞 스테이지에서 쓰러졌거나 이어하기 전에 쓰러졌으면 까닭이 남아 있지 않다.
func _fallen_party() -> Dictionary[CombatUnit, String]:
	var fallen: Dictionary[CombatUnit, String] = {}
	if _is_run_lost() and not _gave_up:
		for unit: CombatUnit in party:
			fallen[unit] = actions.resolution.fallen_causes.get(unit, tr("전투 불능"))
	return fallen


## 전멸했거나 전투를 포기해 런이 끝났는지(#1164).
func _is_run_lost() -> bool:
	return actions.is_over() and not actions.is_victory()


## 런이 끝난 저장을 지운다. 스위치가 꺼진 검사·장면 직접 실행·테스트 진입은 사용자의 저장을 건드리지 않는다.
func _delete_ended_save() -> void:
	if GameSave.autosave and GameSave.has_save():
		GameSave.delete()


func _finish_preparation() -> void:
	if preparation.before_battle:
		# 다음 스테이지로 넘기지 않는다. 막을 시작할 때처럼 낀 장비의 HP와 스킬 횟수를 채우고 마법 슬롯을 회복한다.
		preparation.before_battle = false
		hud.show()
		_start_stage(true)
		return
	if not actions.is_over() or actions.busy or _enemy_turn_running or _victory_waiting or not actions.is_victory():
		return
	# 정비에서 받은 보상까지 거점에서 팔고 쓸 수 있게 정비가 먼저다.
	if _enter_hub():
		return
	progress.advance()
	if progress.graduated:
		# 졸업 화면이 뜨는 순간 저장을 지운다. 이어하기로 마지막 정비 화면에 돌아가지 않는다 (#209 9번).
		_delete_ended_save()
		_update_turn_ui()
		return
	_start_stage(progress.starts_act())


func _process(delta: float) -> void:
	if _last_kill_slowmo:
		var unscaled_delta: float = delta / Engine.time_scale if Engine.time_scale > 0.0 else delta
		_last_kill_slowmo_left = maxf(0.0, _last_kill_slowmo_left - minf(unscaled_delta, LAST_KILL_SLOWMO_MAX_STEP))
		if _last_kill_slowmo_left <= 0.0:
			_last_kill_slowmo = false
	if _save_pending and GameSave.autosave and _can_save():
		_autosave(combat_state())
	_sync_time_scale()
	_refresh_status_hover()
	_refresh_camera_card()
	if not _skipped_units.is_empty() and not _enemy_turn_running and not actions.busy:
		_show_skipped_turns()
	var actor: CombatUnit = turns.current_unit
	if (not waiting_for_start and actor != null and not actor.is_ally and not actions.busy
		and not actions.is_over() and not _enemy_turn_running):
		_play_enemy_turn(actor)


func _desired_time_scale() -> float:
	if _last_kill_slowmo:
		return LAST_KILL_SLOWMO_SCALE
	# 반응 확인 창과 전투 종료·승리 대기 중에는 가속하지 않고 보통 속도로 둔다.
	if ((_enemy_turn_running or _skip_shown != null) and not actions.is_over() and not _victory_waiting
			and not hud.is_reaction_open() and Input.is_key_pressed(KEY_SPACE)):
		return ENEMY_FAST_SPEED
	return 1.0


func _sync_time_scale() -> void:
	Engine.time_scale = _desired_time_scale()


func _play_enemy_turn(actor: CombatUnit) -> void:
	_enemy_turn_running = true
	_enemy_shown = false
	_turn_actions = 0
	actions.reaction_answers.clear()
	if GameSave.autosave:
		_turn_start = combat_state()
	# 연출이 없는 적도 누구의 차례인지 먼저 보인다. 이어하기로 다시 실행하는 행동 앞에서는 멈추지 않는다.
	var turn_timer: SceneTreeTimer = null
	if not _replaying():
		turn_timer = get_tree().create_timer(CombatPresentation.duration(ENEMY_TURN_MIN_TIME), false)
		await _show_enemy_action()
	var before: Array = _action_state(actor)
	await enemy_ai.play_turn(actor, actions, _pause_enemy_action)
	if turn_timer != null and is_inside_tree() and not actions.is_over():
		await _explain_idle_turn(actor, _action_state(actor) == before)
		if turn_timer.time_left > 0.0:
			await turn_timer.timeout
	_replay_actions = 0
	actions.replay_answers.clear()
	_turn_start = {}
	_batch_turn_ui(func() -> void:
		if not actions.is_over() and turns.current_unit == actor:
			turns.end_turn()
		_enemy_turn_running = false
		_update_turn_ui())


## 유닛이 턴에 무엇이든 했는지 견줄 값. 자리와 남은 행동·보조 행동이 그대로면 아무것도 하지 못한 것이다.
func _action_state(unit: CombatUnit) -> Array:
	return [unit.cell, unit.action_left, unit.bonus_action_left]


## 넘어졌거나 아무것도 하지 못한 적의 까닭을 머리 위에 띄우고 기록에 남긴다. 읽을 만큼 기다린다.
func _explain_idle_turn(actor: CombatUnit, idle: bool) -> void:
	if actor.hit_points <= 0 or not (idle or actor.fallen):
		return
	if actor.fallen or actor.oil_slipped:
		await _show_idle_note(actor, tr("넘어짐"))
	elif actor.movement_left <= 0:
		await _show_idle_note(actor, tr("이동 불가"))
	else:
		await _show_idle_note(actor, tr("대기"))


## 유닛이 쉰 까닭 하나를 IDLE_NOTE_TIME 동안 보인다. 그림은 머리 위 상태 아이콘이 이미 보이므로 글만 붙인다.
func _show_idle_note(unit: CombatUnit, reason: String) -> void:
	hud.add_log(tr("%s 턴 넘김: %s") % [unit.get_display_name(), reason])
	hud.note_tag.show_note(unit, reason)
	await get_tree().create_timer(CombatPresentation.duration(IDLE_NOTE_TIME), false).timeout
	hud.note_tag.clear()


func _on_turn_skipped(unit: CombatUnit) -> void:
	if not _replaying() and not waiting_for_start:
		_skipped_units.append(unit)


## 기절해 건너뛴 턴을 차례대로 보인다. 그동안은 다음 유닛이 움직이지 않는다.
func _show_skipped_turns() -> void:
	var generation: int = map.revision
	actions.busy = true
	while not _skipped_units.is_empty() and not actions.is_over():
		var unit: CombatUnit = _skipped_units.pop_front()
		if unit.hit_points <= 0:
			continue
		_skip_shown = unit
		_update_turn_ui()
		hud.show_unit(unit)
		# 적 턴처럼 누구의 차례인지 먼저 보이고 까닭을 띄운다. 둘을 더하면 ENEMY_TURN_MIN_TIME이다.
		await get_tree().create_timer(CombatPresentation.duration(ENEMY_TURN_MIN_TIME - IDLE_NOTE_TIME), false).timeout
		if is_inside_tree() and generation == map.revision and not actions.is_over():
			await _show_idle_note(unit, tr("기절"))
		# 기다리는 동안 전투를 떠났거나 새 스테이지를 만들었으면 새 상태를 건드리지 않는다.
		if not is_inside_tree() or generation != map.revision:
			return
	_skipped_units.clear()
	_skip_shown = null
	actions.busy = false
	_update_turn_ui()


## 적 행동 하나가 끝날 때마다 AI가 부른다. 저장한 뒤 무엇을 했는지 볼 만큼 기다린다.
func _pause_enemy_action() -> void:
	_turn_actions += 1
	if _turn_actions < _replay_actions:
		return
	_replay_actions = 0
	# 저장한 답은 저장한 행동까지만 쓴다. 규칙이 바뀌어 남은 답이 이어지는 새 행동에 쓰이지 않게 한다.
	actions.replay_answers.clear()
	if GameSave.autosave and not _turn_start.is_empty() and not _is_run_lost():
		# AI는 턴 안의 진행을 지역 값으로 들고 있어 중간 상태에서 다시 시작하면 다른 선택을 할 수 있다.
		# 그래서 턴 시작 상태와 끝낸 행동 수, 아군의 반응 답을 저장하고 이어하기가 같은 난수로 다시 실행한다.
		var state: Dictionary = _turn_start.duplicate()
		state["replay"] = {"actions": _turn_actions, "reactions": actions.reaction_answers.duplicate()}
		_autosave(state)
	if actions.is_over():
		return
	# 연출 타이머는 일시정지 메뉴가 열린 동안 멈춘다.
	await get_tree().create_timer(CombatPresentation.duration(ENEMY_PAUSE_TIME), false).timeout


## 적 턴의 첫 행동 전에 한 번 멈춰 행동할 적을 보여 준다. 이어하기로 다시 실행한 턴에서는 새 행동의 연출 앞에서 멈춘다.
func _show_enemy_action() -> void:
	if not _enemy_turn_running:
		return
	if not _enemy_shown:
		_enemy_shown = true
		await get_tree().create_timer(CombatPresentation.duration(ENEMY_PAUSE_TIME), false).timeout
		# 턴 이동(#516 2절)이 멈춤보다 길면 카메라가 닿을 때까지 더 기다린다. 일시정지 중에는 게임 시간이 멈춘다.
		while camera.is_turning() or camera.is_glancing():
			await get_tree().process_frame


## 행동이 끝나 연출·반응 확인 창을 기다리지 않는 순간. 확정 전 입력(선택·미리보기)은 상태를 바꾸지 않는다.
## 끝난 런은 저장하지 않는다.
func _can_save() -> bool:
	return (not actions.busy and not _enemy_turn_running and actions.pending_reactor == null
		and not progress.graduated and not _is_run_lost())


## 쓰기에 실패하면 이전 저장이 남고 다음 행동이 끝날 때 다시 쓴다. 매 프레임 다시 쓰지 않는다.
func _autosave(state: Dictionary) -> void:
	_save_pending = false
	var sections: Dictionary = CombatSnapshot.capture_sections(state, party_kinds, preparation.visible,
		hub_screen.rules.save_state() if hub_screen != null else null)
	if GameSave.write(progress.act_number(), progress.stage_in_act(), sections) == OK:
		autosaved.emit()


## 이어하기가 끝낸 적 행동을 다시 실행하는 중인지. 연출·팝업·소리를 건너뛴다.
func _replaying() -> bool:
	return _turn_actions < _replay_actions


func _on_unit_selected(unit: CombatUnit) -> void:
	if actions.busy or actions.is_over() or _victory_waiting or unit not in units or unit.hit_points <= 0:
		return
	selection.clear_preview()
	if waiting_for_start:
		hud.show_unit(unit)
		return
	# 조작 가능한 아군만 전환한다. 다른 초상은 정보만 표시한다.
	turns.select_unit(unit)
	selection.inspect(unit)
	_update_turn_ui()


## `턴 종료`를 눌렀을 때. 때릴 수 있는 적을 두고 행동이 남았으면 한 번 더 묻는다. 설정에서 끈다.
## 튜토리얼이 `턴 종료`를 누르라고 짚는 동안에는 묻지 않는다.
func _request_end_turn() -> void:
	if hud.is_question_open():
		return
	if (GameSettings.end_turn_check_enabled and _ally_input_open()
			and tutorial.current_step() != TutorialContent.END_TURN and _can_still_attack(turns.current_unit)):
		hud.ask_end_turn(turns.current_unit)
	else:
		_end_turn()


## 행동이 남았고, 지금 자리나 걸어갈 수 있는 자리에서 기본 공격 사거리에 드는 적이 있는지. 엄폐는 보지 않는다. 공격하면 집중이 끝날 때는 세지 않는다.
## 집중을 유지한 채 공격할 수 있어도 걸으면 끝나므로 지금 자리의 사거리만 본다.
## 넘어졌으면 일어설 이동력이 있을 때 지금 자리의 사거리만 본다.
func _can_still_attack(unit: CombatUnit) -> bool:
	var skill: String = CombatActionRules.basic_attack(unit)
	if (unit.action_left <= 0 or not CombatActionRules.is_ready(unit, skill)
			or not CombatActionRules.concentration_breaks(unit, skill).is_empty()):
		return false
	var attack_range: int = CombatActionRules.range_bounds(unit, skill).y
	var holding: bool = not unit.concentrations().is_empty()
	var in_place: bool = (holding and not unit.fallen) or actions.can_stand_up(unit)
	var reach: Array[Vector2i] = []
	if not holding:
		reach = actions.attack_reach_cells(unit, skill)
	return units.any(func(enemy: CombatUnit) -> bool:
		return (not enemy.is_ally and enemy.hit_points > 0 and (enemy.cell in reach
			or in_place and CombatGrid.in_range(unit.cell, enemy.cell, attack_range)
			and (attack_range > 1 or actions.grid.are_surrounding(unit.cell, enemy.cell)))))


func _end_turn() -> void:
	if (not waiting_for_start and turns.current_unit != null and turns.current_unit.is_ally
		and not actions.busy and not actions.is_over() and not _victory_waiting):
		tutorial.turn_ending()
		move_undo.clear()
		camera.center_after_turn()
		_batch_turn_ui(turns.end_turn)


func _on_action_selected(action: String) -> void:
	var actor: CombatUnit = turns.current_unit
	if waiting_for_start or actor == null or not actor.is_ally or actions.busy or actions.is_over() or _victory_waiting:
		return
	var command: CombatSelection.Command = selection.choose_action(actor, actions, action)
	if not command.is_empty():
		await _execute_command(actor, command)
		return
	_update_turn_ui()


## 집중을 끝내도 되는지 묻는 창에 답했다. 기다리던 명령을 실행한다.
func _on_concentration_answered(ended: Array) -> void:
	var command: CombatSelection.Command = _asked_command
	_asked_command = null
	if command != null and not ended.is_empty() and _ally_input_open():
		command.ended_concentrations = ended
		await _execute_command(turns.current_unit, command)
	else:
		# 창이 떠 있는 동안 숨긴 안내를 되돌린다.
		_update_turn_ui()


## 집중 칸의 끝내기와 1턴 더.
func _run_concentration(skill: String, kind: CombatSelection.Command.Kind) -> void:
	if _ally_input_open():
		await _execute_command(turns.current_unit, selection.concentration_command(kind, skill))


## 바닥 아이템 이름과 효시·지각 해일의 겨눈 방향을 마우스가 올라간 칸에 맞춘다.
func _hover_floor(screen_position: Vector2) -> void:
	var local_point: Vector2 = map.to_local(get_canvas_transform().affine_inverse() * screen_position)
	# 효시와 지각 해일은 누르기 전에도 마우스가 가리키는 쪽을 보이므로, 누를 때와 같은 칸을 읽는다.
	var aiming: bool = selection.selected_action in CombatActionRules.FREE_FACING_ACTIONS and turns.current_unit != null
	var cell: Vector2i = map.surface_to_map(local_point)
	if aiming:
		cell = _facing_at(turns.current_unit, local_point)
	# 창이나 버튼 위에서는 그 아래 깔린 칸을 가리키는 것이 아니다.
	elif get_viewport().gui_get_hovered_control() != null:
		cell = Vector2i(-1, -1)
	_facing_kept = aiming and get_viewport().gui_get_hovered_control() != null
	_point_at(cell)


## 마우스가 가리키는 칸을 바꾸고, 그 칸에 따라 달라지는 표시를 맞춘다.
func _point_at(cell: Vector2i) -> void:
	if cell == selection.hover_cell:
		return
	map.point_at(cell)
	if selection.set_hover_cell(cell, actions):
		_update_turn_ui()
	else:
		_refresh_stand_reach()


## 마우스가 이동 칸을 옮겨 갈 때 그 칸에서 닿는 칸과 맞힐 수 있는 적만 다시 보인다. 화면 전체 갱신을 되풀이하지 않는다.
func _refresh_stand_reach() -> void:
	# 도착 칸을 고른 동안에는 어디를 가리켜도 고른 칸을 보인다.
	if waiting_for_start or _skip_shown != null or not selection.preview_path.is_empty():
		return
	var reach: CombatSelection.StandReach = selection.stand_reach(turns.current_unit, actions, units)
	# 가리킨 칸도 방금까지 가리키던 칸도 없으면 다른 동작의 강조를 건드리지 않는다.
	if reach.stand == _reach_stand:
		return
	_reach_stand = reach.stand
	map.show_stand_reach(reach.cells, reach.target_cells(), reach.stand)
	for unit: CombatUnit in units:
		unit.is_previewed = unit in reach.targets


## 집중을 끝내도 되는지 묻는 동안 기다리는 명령.
var _asked_command: CombatSelection.Command
## 적 위협 범위(#556). T로 켜고 끄며 기본은 꺼짐이다. 저장하지 않는다.
var threat_visible: bool = false
## 마우스가 올라간 적(몸통 또는 턴 순서 초상). 있으면 그 적의 범위만 보인다.
var _threat_unit: CombatUnit
## 마우스가 지금 올라간 유닛. THREAT_HOVER_DELAY초 머물면 정보를 보이고, 적이면 _threat_unit이 된다.
var _threat_candidate: CombatUnit
const THREAT_HOVER_DELAY: float = 0.25
var _threat_hover_timer: Timer = Timer.new()
var _body_hover_unit: CombatUnit
var _portrait_hover_unit: CombatUnit
## 마지막으로 호버를 거둔 차례의 유닛. 차례나 조작할 아군이 바뀌면 잠깐 보이던 정보와 공격 범위를 거둔다.
var _hover_turn_unit: CombatUnit
## 호버를 거둔 뒤 마우스가 다시 움직이기를 기다리는 중인지.
var _hover_awaits_motion: bool = false
## 호버를 마지막으로 맞춘 화면 이동과 배율.
var _hover_view: Transform2D
var _cover_hover_screen: Vector2 = Vector2.INF
## 마지막 마우스 이동이 상태 아이콘을 가리켰는지. 참인 동안 `_refresh_status_hover`가 다시 찾는다.
var _status_hovering: bool = false
var _cover_hover_unit: CombatUnit
var _cover_hover_prop: CombatGrid.Prop
## 겹화살표로 겨누고 있는 유닛.
var _aimed_unit: CombatUnit
## 칸을 겨누는 동작을 고른 동안, 누르면 골라질 칸.
var _cover_hover_cell: Vector2i = Vector2i(-1, -1)


func _on_unit_hovered(unit: CombatUnit) -> void:
	_portrait_hover_unit = unit
	_sync_threat_hover()


## 칸 윗면 마름모(`contains_surface`) 안에 local_point가 들어가는 살아 있는 유닛을 화면 앞쪽부터 돌려준다(#735).
func _units_at_point(local_point: Vector2, visible_only: bool = false) -> Array[CombatUnit]:
	var found: Array[CombatUnit] = []
	for unit: CombatUnit in units:
		if unit.hit_points > 0 and (not visible_only or unit.visible) and map.contains_surface(unit.cell, local_point):
			found.append(unit)
	found.sort_custom(_drawn_in_front)
	return found


## a가 b보다 화면 앞(나중)에 그려지는지. Units의 y 정렬과 같은 순서다.
static func _drawn_in_front(a: CombatUnit, b: CombatUnit) -> bool:
	if a.position.y != b.position.y:
		return a.position.y > b.position.y
	return a.get_index() > b.get_index()


func _hovered_unit_at(world_position: Vector2) -> CombatUnit:
	var local_point: Vector2 = map.to_local(world_position)
	var candidates: Array[CombatUnit] = _units_at_point(local_point, true)
	return candidates[0] if not candidates.is_empty() else actions.grid.unit_at(
		map.surface_to_map(local_point))


func _hover_enemy_body(screen_position: Vector2) -> void:
	var world_position: Vector2 = get_canvas_transform().affine_inverse() * screen_position
	var found: CombatUnit = _hovered_unit_at(world_position)
	_hover_awaits_motion = false
	# 맵을 가린 패널 위에서는 그 뒤의 유닛을 보고 있는 것이 아니다.
	_body_hover_unit = null if hud.is_over_panel(screen_position) else found
	_sync_threat_hover()
	_hover_cover(screen_position, world_position, found)


## 마우스가 가만히 있는 동안 유닛이나 화면이 움직였으면 지금 마우스 아래의 유닛을 다시 찾는다.
func _refresh_body_hover() -> void:
	if _hover_awaits_motion:
		return
	_body_hover_unit = null
	# 반사신경 칸을 고르는 동안에는 이동 입력이 호버까지 오지 않으므로 지금 마우스 자리를 본다.
	var mouse: Vector2 = get_viewport().get_mouse_position()
	if _cover_hover_screen != Vector2.INF and not _is_screen_open() and not hud.is_over_panel(mouse):
		_body_hover_unit = _hovered_unit_at(get_canvas_transform().affine_inverse() * mouse)
	_sync_threat_hover()


## 유닛 위 상태 아이콘에 마우스가 오르면 그 상태 설명을, 점 셋이면 숨은 상태 모두의 설명을 띄운다(#963).
## 아이콘이 겹치면 앞에 그려진 유닛의 것을 고른다(#986).
func _hover_status_icons(screen_position: Vector2, in_place: bool = false) -> void:
	if not in_place:
		_status_hovering = false
	# 창이 설명을 가린 동안에는 글도 비워, 창이 닫히면 설명을 새로 띄운다.
	if (get_viewport().gui_get_hovered_control() == null and not _is_screen_open()
			and not hud.is_status_tip_blocked() and not hud.is_aiming()):
		var world_position: Vector2 = get_canvas_transform().affine_inverse() * screen_position
		var front: CombatUnit = null
		var front_slot: Dictionary = {}
		for unit: CombatUnit in units:
			if unit.hit_points > 0 and unit.is_visible_in_tree() and (front == null or _drawn_in_front(unit, front)):
				var slot: Dictionary = unit.status_slot_at(unit.to_local(world_position))
				if not slot.is_empty():
					front = unit
					front_slot = slot
		if front != null:
			_status_hovering = true
			var tips: PackedStringArray = []
			for entry: Dictionary in front_slot["entries"]:
				tips.append(CombatStatusClock.map_tip(entry))
			hud.show_status_tip(tips, front.get_global_transform_with_canvas() * (front_slot["rect"] as Rect2), in_place)
			return
	hud.hide_status_tip()


## 마우스가 멈춘 채 상태가 바뀌거나 유닛이 쓰러지거나 카메라가 움직여도 설명이 지금 화면과 맞게 한다(#986).
## 마우스가 아이콘 위에서 멈춘 동안이나 개미지옥이 깔렸거나 맵 설명이 떠 있는 동안에만 다시 찾아, 평소 프레임에는 비용이 없다. 아이콘이 잠깐 비켰다 돌아와도 설명이 다시 뜬다.
## 화면이 흔들리는 순간(#982)에는 아이콘이 몇 px 밀렸다 돌아오므로 설명을 그대로 둔다.
## 반응 창·정비 화면·일시정지는 마우스 이동을 가로채므로 마지막 이동 입력이 아니라 지금 마우스 자리를 본다.
func _refresh_status_hover() -> void:
	if camera.shake_offset() != Vector2i.ZERO:
		return
	if get_canvas_transform() != _hover_view:
		_hover_view = get_canvas_transform()
		_refresh_body_hover()
		var mouse: Vector2 = get_viewport().get_mouse_position()
		if _cover_hover_screen != Vector2.INF and not _is_screen_open() and not hud.is_over_pinned(mouse):
			_hover_floor(mouse)
		_hover_place()
	# 마우스를 둔 채 키로 고정하면 이동 입력 없이 창이 유닛을 덮는다.
	if _cover_hover_screen != Vector2.INF and hud.is_over_pinned(get_viewport().get_mouse_position()):
		_leave_field()
	if _status_hovering:
		_hover_status_icons(get_viewport().get_mouse_position(), true)
	# 칸 설명도 지금 마우스 아래와 맞춘다. 아이콘 설명이 뜨거나 사라지면 자리를 비우거나 잇는다. 설명이 떠 있는 동안에는 걸어가는 유닛도 피한다.
	# 떠 있는 설명도 모래 장판도 없으면 찾지 않는다.
	if actions.grounds.has_sand() or not hud.unit_tip_text().is_empty():
		_hover_place()


## 유닛이 없는 칸에 마우스를 올리면 그 칸의 사물, 장판, 지형이 하는 일을 띄운다. 유닛이 있으면 개미지옥과 모래폭풍의 제약만 띄운다(마법사 문서 「개미지옥」 표시).
## 마우스가 멈춘 채 장판이나 유닛이 바뀌어도 맞도록 화면 갱신에서도 부른다. 상태 아이콘 설명이 있으면 그것을 먼저 보인다.
func _hover_place() -> void:
	var tips: PackedStringArray = []
	var details: PackedStringArray = []
	var spot: Rect2
	if (_cover_hover_screen != Vector2.INF and not _is_screen_open() and not _is_aiming()
			and hud.status_tip_text().is_empty() and not dice_view.visible and get_viewport().gui_get_hovered_control() == null):
		# 반사신경 칸을 고르는 동안에는 이동 입력이 여기까지 오지 않으므로 지금 마우스 자리를 본다.
		var unit: CombatUnit = _hovered_unit_at(get_global_mouse_position())
		if unit == null:
			var point: Vector2 = map.to_local(get_global_mouse_position())
			var cell: Vector2i = map.surface_to_map(point)
			# 낭떠러지에는 바닥이 없어 윗면으로 찾지 못한다.
			if cell == Vector2i(-1, -1) and map.local_to_map(point) in actions.grid.pits:
				cell = map.local_to_map(point)
			if cell != Vector2i(-1, -1):
				tips = actions.place_tips(cell)
				details = actions.place_details(cell)
				# 칸 윗면에, 그 위로 솟은 사물이나 나무의 높이를 더한다.
				var top: Vector2 = Vector2(map.tile_set.tile_size) / 2.0
				var rise: float = 24.0 if cell in actions.grid.trees else 14.0 if actions.grid.prop_at(cell) != null else 0.0
				spot = map.get_global_transform_with_canvas() * Rect2(
					map.map_to_surface(cell) - top - Vector2(0, rise), top * 2.0 + Vector2(0, rise))
		else:
			for entry: Dictionary in actions.grounds.sand_entries(unit):
				var layers: PackedStringArray = (entry["tooltip"] as String).split(HoverTooltip.DETAIL_BREAK)
				tips.append(layers[0])
				details.append_array(layers.slice(1))
			spot = _body_screen_rect(unit)
	if tips.is_empty():
		hud.hide_unit_tip()
	else:
		var bodies: Array[Rect2] = []
		for other: CombatUnit in units:
			if other.is_visible_in_tree():
				bodies.append(_body_screen_rect(other))
		hud.show_unit_tip(tips, details, spot, bodies)


## 유닛의 몸과 머리 위 HP 바, 상태 아이콘이 차지하는 화면 자리.
func _body_screen_rect(unit: CombatUnit) -> Rect2:
	var body: Rect2 = (unit.get_global_transform_with_canvas() * Rect2(-12, unit.floor_offset_y - 24, 24, 30)).merge(unit.bar_screen_rect())
	var icons: Rect2 = unit.get_status_area()
	return body.merge(icons) if icons.has_area() else body


## 아군이 동작을 골랐거나 대상·칸을 한 번 눌러 미리 보는 중인지.
func _is_aiming() -> bool:
	return (turns.current_unit != null and turns.current_unit.is_ally and not waiting_for_start
		and (not selection.is_default_mode() or selection.preview_target != null
			or selection.preview_prop != null or not selection.preview_path.is_empty()))


## 마우스가 맵을 가린 고정 설명 위로 갔을 때, 그 아래 유닛과 칸의 호버 표시를 모두 거둔다.
func _leave_field() -> void:
	_body_hover_unit = null
	_sync_threat_hover()
	_cover_hover_screen = Vector2.INF
	_refresh_cover_hover(false)
	_status_hovering = false
	hud.hide_status_tip()
	hud.hide_unit_tip()
	# 효시와 지각 해일은 설명 위에서도 마지막 방향을 지킨다. 그만두면 그때 비운다(_update_turn_ui).
	_facing_kept = selection.selected_action in CombatActionRules.FREE_FACING_ACTIONS
	if not _facing_kept:
		_point_at(Vector2i(-1, -1))


## 겨눈 것을 보일 때인지. 쏘기 시작하면(actions.busy) 모두 거둔다.
func _aim_open() -> bool:
	return not waiting_for_start and not _is_screen_open() and not actions.is_over() and not actions.busy and _skip_shown == null


func _shot_open() -> bool:
	return _aim_open() and (selection.is_direct_fire_active(turns.current_unit) or not selection.shot_action(turns.current_unit, actions).is_empty())


func _hover_cover(screen_position: Vector2, world_position: Vector2, hovered_unit: CombatUnit) -> void:
	_cover_hover_screen = screen_position
	_find_cover_hover(world_position, hovered_unit)
	_refresh_cover_hover(false)
	# 앞 판정의 남은 결과 창이 새로 겨눈 적이나 막힌 점줄을 가리면 거둔다.
	var ends: PackedVector2Array = map.aim_focus_on_screen()
	var window: Rect2 = dice_view.window_rect()
	if not ends.is_empty() and window.has_area():
		var corners: PackedVector2Array = [window.position, Vector2(window.end.x, window.position.y), window.end, Vector2(window.position.x, window.end.y)]
		if not Geometry2D.intersect_polyline_with_polygon(ends, corners).is_empty():
			dice_view.dismiss()


func _find_cover_hover(world_position: Vector2, hovered_unit: CombatUnit) -> void:
	_cover_hover_unit = hovered_unit
	_cover_hover_prop = null
	_cover_hover_cell = Vector2i(-1, -1)
	if not _shot_open():
		return
	var local_point: Vector2 = map.to_local(world_position)
	_cover_hover_prop = map.prop_at_point(local_point)
	if CombatActionRules.target_mode(selection.selected_action) == CombatActionRules.TargetMode.AIM_CELL:
		_cover_hover_cell = _aimed_cell_at(local_point)


## 마우스 아래 유닛·사물을 다시 찾는다. 마우스가 막 움직여 호출자가 이미 구한 값이면 recompute를 false로 재사용한다(#840).
func _refresh_cover_hover(recompute: bool = true) -> void:
	var hover: CombatSelection.CoverHover = CombatSelection.CoverHover.new()
	if not _shot_open() or _cover_hover_screen == Vector2.INF:
		_cover_hover_unit = null
		_cover_hover_prop = null
		_cover_hover_cell = Vector2i(-1, -1)
	else:
		if recompute:
			var world_position: Vector2 = get_canvas_transform().affine_inverse() * _cover_hover_screen
			_find_cover_hover(world_position, _hovered_unit_at(world_position))
		hover = selection.evaluate_cover_hover(
			turns.current_unit, actions, units, _cover_hover_unit, _cover_hover_prop, _cover_hover_cell)
	if hover.active and hover.result.blocked:
		hud.show_cover_reason(hover.result.reason, _cover_hover_screen,
			map.map_to_surface(hover.target_cell).x < map.map_to_surface(turns.current_unit.cell).x)
	else:
		hud.hide_cover_reason()
	_show_aim(hover)


## 마우스가 가리킨 것을, 없으면 눌러 고른 것을 짚는다. 맞힐 수 있으면 발밑 칸과 머리 위 화살표만, 막히면 막는 것 앞까지의 점줄을 보인다.
## 근접 공격은 고른 유닛에만 표시를 단다.
func _show_aim(hover: CombatSelection.CoverHover) -> void:
	var actor: CombatUnit = turns.current_unit
	var target: CombatUnit = null
	var side: int = 0
	map.clear_aim()
	if _aim_open() and actor != null and actor.is_ally:
		var picked: CombatSelection.CoverHover = selection.evaluate_chosen_shot(actor, actions, units)
		if not hover.active:
			hover = picked
		target = hover.unit if hover.active else selection.chosen_unit(actor, actions)
		if picked.active:
			# 눌러 고른 쪽으로 몸을 돌린다. 마우스가 스치기만 할 때는 돌지 않는다.
			side = signi(roundi(map.map_to_surface(picked.target_cell).x - map.map_to_surface(actor.cell).x))
		if hover.active and hover.result.blocked:
			_show_blocked_aim(actor, hover, side)
		elif hover.active or target != null:
			map.show_clear_aim(hover.target_cell if hover.active else target.cell)
			if target != null:
				# 밀려나는 중인 유닛은 도착할 칸에 선 것으로 짚는다.
				map.mark_target(map.map_to_surface(target.cell) + Vector2(0, target.overhead_rect().position.y - target.floor_offset_y))
	# 쏘기 시작한 뒤에는 공격 동작이 몸을 돌린다. 그 전에 되돌리면 한 번 번쩍 뒤돈다.
	if not actions.busy:
		for unit: CombatUnit in units:
			unit.aim_side = side if unit == actor else 0
	# 행동을 써서 쏠 수 없으면 까닭만 알리는 것이라 겨눈 것으로 치지 않는다.
	if hover.active and selection.shot_action(actor, actions).is_empty():
		target = null
	# 겨누는 적의 공격 범위는 겨누고 쏘는 동안 숨긴다. 쏘는 순간 풀면 주사위를 보는 동안 붉은 범위가 새로 켜진다.
	if target == _aimed_unit or actions.busy:
		return
	_aimed_unit = target
	if _threat_unit != null:
		_refresh_threat()


## 활에서 막힌 자리까지 점줄을 잇는다. 등진 쪽을 가리켰으면 활이 반대쪽에 있으므로 몸에서 시작한다.
func _show_blocked_aim(actor: CombatUnit, hover: CombatSelection.CoverHover, side: int) -> void:
	var surface: Vector2 = map.map_to_surface(actor.cell)
	var aimed: Vector2 = map.map_to_surface(hover.target_cell) + (hover.unit.body_center() - Vector2(0, hover.unit.floor_offset_y) if hover.unit != null else Vector2(0, -8))
	var turn: int = signi(roundi(aimed.x - surface.x))
	var left: bool = actor.facing_left if side == 0 else side < 0
	var away: bool = turn != 0 and (turn < 0) != left
	var start: Vector2 = surface + (actor.body_center() - Vector2(0, actor.floor_offset_y) if away else CombatPresentation.muzzle(actor, left))
	map.show_blocked_aim(start, aimed, hover.result.hit_t, hover.result.blocking_cells, units)


## 조작하는 유닛의 HP 바부터 발밑까지(화면 자리). 명중률 표가 덮지 않는다.
func _actor_on_screen() -> PackedVector2Array:
	var actor: CombatUnit = turns.current_unit
	if actor == null or not actor.is_visible_in_tree():
		return []
	var bar: Vector2 = actor.bar_screen_rect().get_center()
	return [bar, actor.get_global_transform_with_canvas() * Vector2(0, actor.floor_offset_y)]


## 유닛(몸통이나 순서 초상)에 THREAT_HOVER_DELAY초 머물면 유닛 정보 칸에 그 유닛을 보이고, 적이면 공격 범위도 그린다.
## 마우스가 스칠 때 번쩍이지 않게 기다린다. 떠나면 바로 되돌린다.
func _sync_threat_hover() -> void:
	var picked: CombatUnit = _portrait_hover_unit if _portrait_hover_unit != null else _body_hover_unit
	if picked != null and (picked.hit_points <= 0 or picked not in units):
		picked = null
	if picked == _threat_candidate:
		return
	_threat_candidate = picked
	hud.peek_unit(null)
	if _threat_unit != null:
		_threat_unit = null
		_refresh_threat()
	if picked == null:
		_threat_hover_timer.stop()
	else:
		_threat_hover_timer.start(THREAT_HOVER_DELAY)


## 차례가 바뀌면 잠깐 보이던 유닛의 정보와 공격 범위를 함께 거두고, 마우스가 움직일 때까지 다시 띄우지 않는다.
func _drop_unit_hover() -> void:
	_body_hover_unit = null
	_threat_candidate = null
	_threat_hover_timer.stop()
	_hover_awaits_motion = true
	hud.peek_unit(null)
	if _threat_unit != null:
		_threat_unit = null
		_refresh_threat()


func _show_threat_hover() -> void:
	var unit: CombatUnit = _threat_candidate if is_instance_valid(_threat_candidate) else null
	hud.peek_unit(unit)
	if unit != null and not unit.is_ally:
		_threat_unit = unit
		_refresh_threat()


## 적별 위협 칸(키는 적의 인스턴스 id와 비워질 칸). 상태가 바뀌는 _update_turn_ui·_build_stage마다 비우고, 호버·T 다시 그리기는 재사용한다(#840).
var _threat_cache: Dictionary[Array, Array] = {}


## 붉은 칸은 거기 서면 맞는 칸이다. 조작하는 아군이 갈 수 있는 칸만 칠해, 넓은 범위가 맵을 덮지 않게 한다.
## T를 켜 두면 적 모두를, 적 하나에 머물면 그 적만 센다. 적 하나에는 지금 선 자리에서 바로 닿는 칸의 둘레도 두른다.
## 전투 시작 전에는 아군들이 첫 턴에 갈 수 있는 칸에서 같은 뜻으로 보인다.
func _refresh_threat() -> void:
	var cells: Dictionary[Vector2i, bool] = {}
	var counts: Dictionary[Vector2i, int] = {}
	if not _is_screen_open() and not actions.is_over():
		var picked: Array[CombatUnit] = []
		if (_threat_unit != null and _threat_unit.hit_points > 0 and _threat_unit in units
				and (_threat_unit != _aimed_unit or _portrait_hover_unit != null)):
			picked.append(_threat_unit)
			for cell: Vector2i in actions.strike_cells(_threat_unit):
				cells[cell] = true
		elif threat_visible:
			picked = _threat_enemies()
		if not picked.is_empty():
			counts = _opening_threat_counts(picked) if waiting_for_start else _threat_counts(picked)
	map.show_threat(cells.keys())
	var acting: CombatUnit = _acting_unit()
	map.show_threat_counts(counts, acting.cell if acting != null else Vector2i(-1, -1))
	hud.set_threat_active(threat_visible)


func _threat_enemies() -> Array[CombatUnit]:
	return units.filter(func(unit: CombatUnit) -> bool:
		return not unit.is_ally and unit.visible and unit.hit_points > 0 and not unit.stealthed)


func _threat_of(enemy: CombatUnit, vacated: Vector2i) -> Array[Vector2i]:
	var key: Array = [enemy.get_instance_id(), vacated]
	if not _threat_cache.has(key):
		_threat_cache[key] = actions.threat_cells(enemy, vacated)
	return _threat_cache[key]


## 조작하는 아군이 갈 수 있는 칸과 서 있는 칸에서 enemies 가운데 때릴 수 있는 적의 수. 적의 차례와 행동 중에는 비어 있다.
## 아군이 떠나면 선 칸이 비므로, 적이 그 칸으로 들어와 때리는 경우까지 센다.
func _threat_counts(enemies: Array[CombatUnit]) -> Dictionary[Vector2i, int]:
	var counts: Dictionary[Vector2i, int] = {}
	var actor: CombatUnit = _acting_unit()
	if actor == null or not actor.is_ally or actions.busy:
		return counts
	var reachable: Dictionary[Vector2i, bool] = {actor.cell: true}
	# 칸을 겨누는 스킬(바위 썰매·바위벽 해제)의 이동 칸은 다른 유닛이 갈 칸이라 세지 않는다.
	if CombatActionRules.target_mode(selection.selected_action) != CombatActionRules.TargetMode.AIM_CELL:
		for cell: Vector2i in movement_cells:
			reachable[cell] = true
	_count_threats(enemies, actor.cell, reachable, counts)
	return counts


## 전투 시작 전에 아군마다 서 있는 칸과 첫 턴에 걸어갈 수 있는 칸에서 때릴 수 있는 적의 수. 두 아군이 갈 수 있는 칸은 큰 쪽을 쓴다.
func _opening_threat_counts(enemies: Array[CombatUnit]) -> Dictionary[Vector2i, int]:
	var counts: Dictionary[Vector2i, int] = {}
	for ally: CombatUnit in units:
		if not ally.is_ally or ally.hit_points <= 0:
			continue
		var reachable: Dictionary[Vector2i, bool] = {ally.cell: true}
		for cell: Vector2i in actions.grid.reachable_cells(ally, ally.get_movement()):
			reachable[cell] = true
		var own: Dictionary[Vector2i, int] = {}
		_count_threats(enemies, ally.cell, reachable, own)
		for cell: Vector2i in own:
			counts[cell] = maxi(own[cell], counts.get(cell, 0))
	return counts


func _count_threats(enemies: Array[CombatUnit], vacated: Vector2i, reachable: Dictionary[Vector2i, bool],
		counts: Dictionary[Vector2i, int]) -> void:
	for enemy: CombatUnit in enemies:
		for cell: Vector2i in _threat_of(enemy, vacated):
			if reachable.has(cell):
				counts[cell] = counts.get(cell, 0) + 1


## T를 켠 채 옮겨 갈 칸을 고르면, 그 칸에서 때릴 수 있는 적의 수를 안내에 적는다. 칸마다 숫자를 깔지 않고 고른 칸에만 알린다.
func _note_danger(preview: CombatSelection.Preview) -> void:
	if not threat_visible or preview.path.is_empty() or selection.preview_path.is_empty() or actions.busy:
		return
	var count: int = _threat_counts(_threat_enemies()).get(selection.preview_cell, 0)
	if count > 0:
		preview.note.warn(tr("적 %d명의 공격 범위") % count)
		preview.show_move_mode = false


func _toggle_threat() -> void:
	if _is_screen_open():
		return
	threat_visible = not threat_visible
	_update_turn_ui()


## 마지막 이동 하나를 되돌린다. 버튼과 `Z`가 함께 쓴다.
func _undo_move() -> void:
	var actor: CombatUnit = turns.current_unit
	if not _ally_input_open():
		return
	# UiSounds 이름을 바로 쓰면 자동 로드 없이 이 스크립트만 읽는 검사가 컴파일되지 않는다.
	var sounds: Node = get_node("/root/UiSounds")
	if not move_undo.can_undo(actor):
		if move_undo.is_locked(actor):
			sounds.call("play", &"ui_disabled")
		return
	sounds.call("play", &"ui_cancel")
	presentation.leave_undone(actor)
	move_undo.undo()
	presentation.settle_undone(actor)
	hud.add_log(tr("%s 이동 취소") % actor.get_display_name())
	selection.reset()
	# 취소한 것이 무빙샷이면 다시 도약할 칸을 고르게 한다.
	selection.offer_moving_shot(actor, actor)
	tutorial.move_undone(actor)
	camera.follow_again()
	_save_pending = true
	_update_turn_ui()


## Esc·Start와 화면의 `[Esc] 메뉴` 버튼이 함께 쓴다.
func _open_pause_menu() -> void:
	# 졸업 화면에는 `타이틀로`만 둔다.
	if progress.graduated:
		return
	# 멈추면 _process가 돌지 않는다. 메뉴에서 바로 타이틀로·종료해도 끝난 행동이 남게 먼저 쓴다.
	if _save_pending:
		_save_now()
	pause_menu.open(not actions.is_over() and not waiting_for_start)


func _input(event: InputEvent) -> void:
	if _skip_roll(event):
		get_viewport().set_input_as_handled()
		return
	if actions.pending_kind == "reflex" and hud.reflex_banner.visible:
		if event is InputEventMouseMotion:
			var world_pos: Vector2 = get_canvas_transform().affine_inverse() * event.position
			var hovered: Vector2i = map.surface_to_map(map.to_local(world_pos))
			_reflex_index = actions.pending_cells.find(hovered)
			_on_reflex_previewed(hovered if _reflex_index >= 0 else Vector2i(-1, -1))
			return
		if (event.is_action_pressed("ui_left") or event.is_action_pressed("ui_up")) and not actions.pending_cells.is_empty():
			get_viewport().set_input_as_handled()
			_reflex_index = wrapi((_reflex_index if _reflex_index >= 0 else 0) - 1, 0, actions.pending_cells.size())
			_on_reflex_previewed(actions.pending_cells[_reflex_index])
			return
		if (event.is_action_pressed("ui_right") or event.is_action_pressed("ui_down")) and not actions.pending_cells.is_empty():
			get_viewport().set_input_as_handled()
			_reflex_index = wrapi(_reflex_index + 1, 0, actions.pending_cells.size())
			_on_reflex_previewed(actions.pending_cells[_reflex_index])
			return
		if event.is_action_pressed("ui_accept") and _reflex_index >= 0 and _reflex_index < actions.pending_cells.size():
			get_viewport().set_input_as_handled()
			var chosen: Vector2i = actions.pending_cells[_reflex_index]
			_reflex_index = -1
			hud.hide_reaction()
			_on_reflex_selected(chosen)
			return
		if event.is_action_pressed("ui_cancel"):
			get_viewport().set_input_as_handled()
			_reflex_index = -1
			hud.hide_reaction()
			actions.resolve_reaction(false)
			_update_turn_ui()
			return
		# 패드 Start 등 pause 입력은 반응 대기 중 일시정지 창을 열지 않고 소비만 한다.
		if event.is_action_pressed("pause"):
			get_viewport().set_input_as_handled()
			return
	if event is InputEventMouseMotion and not _is_screen_open() and hud.is_over_pinned(event.position):
		_leave_field()
	elif event is InputEventMouseMotion and not _is_screen_open():
		_hover_floor(event.position)
		_hover_enemy_body(event.position)
		_hover_status_icons(event.position)
		_hover_place()
	if (event is InputEventKey and event.physical_keycode == KEY_T and not _is_screen_open()
			and not event.is_command_or_control_pressed()):
		get_viewport().set_input_as_handled()
		if event.pressed and not event.echo:
			_toggle_threat()
		return
	# Ctrl+Z와 Cmd+Z도 받는다.
	if event is InputEventKey and event.physical_keycode == KEY_Z and not _is_screen_open():
		get_viewport().set_input_as_handled()
		if event.pressed and not event.echo:
			_undo_move()
		return
	if HoverTooltip.is_detail_key(event) and not _is_screen_open() and hud.aim_tag.toggle_detail():
		get_viewport().set_input_as_handled()
		_update_turn_ui()
		return
	# 반응·정비 확인 창이 떠 있으면 그 창이 Esc·Start를 먼저 받는다. Esc는 지금처럼 반응을 넘긴다.
	if event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		if get_viewport().gui_is_dragging():
			get_viewport().gui_cancel_drag()
			return
		_open_pause_menu()
		return
	if event is InputEventKey and event.keycode == KEY_SPACE and not actions.is_over() and not _is_screen_open():
		# Space는 적 턴 가속 키다. 포커스된 버튼(턴 종료 등)을 누르지 않게 소비한다. 정비 화면에서는 버튼을 누른다.
		get_viewport().set_input_as_handled()
		return
	# 숫자 키 1~9는 스킬 바의 버튼을 왼쪽부터 고른다. 자판 배열과 관계없이 윗줄 숫자 자리를 쓴다.
	if event is InputEventKey and event.physical_keycode >= KEY_1 and event.physical_keycode <= KEY_9:
		if event.pressed and not event.echo and _ally_input_open():
			get_viewport().set_input_as_handled()
			hud.focus_action_slot(event.physical_keycode - KEY_1, true)
		return
	# 포커스가 없으면 좌우 방향키·D-pad가 스킬 바의 첫 버튼으로 들어간다.
	if ((event.is_action_pressed("ui_left") or event.is_action_pressed("ui_right"))
		and get_viewport().gui_get_focus_owner() == null and _ally_input_open()):
		get_viewport().set_input_as_handled()
		hud.focus_action_slot(0, false)
		return
	if event is not InputEventKey or event.keycode != KEY_TAB or _is_screen_open() or waiting_for_start:
		return
	# GUI보다 먼저 소비해 전투 중 기본 Tab 포커스 이동을 막는다.
	get_viewport().set_input_as_handled()
	if not event.pressed or event.echo or not _ally_input_open():
		return
	var actor: CombatUnit = turns.current_unit
	var group: Array[CombatUnit] = turns.get_current_group()
	var index: int = group.find(actor)
	var direction: int = -1 if event.shift_pressed else 1
	for step: int in range(1, group.size() + 1):
		var unit: CombatUnit = group[wrapi(index + step * direction, 0, group.size())]
		if turns.select_unit(unit):
			selection.inspect(unit)
			_update_turn_ui()
			return


## 굴림을 기다리는 동안의 왼쪽 클릭·Space·확인 키는 굴림을 바로 넘기는 데만 쓰고 참을 돌려준다. 누름을 여기서 소비하므로
## 다음 명령이나 카메라의 클릭으로 새지 않는다. 누를 수 있는 버튼 위의 클릭은 그 버튼에 남긴다.
## 굴림이 끝났으면 누름은 남아 있는 결과 창만 거두고 원래 쓰임으로 이어진다.
func _skip_roll(event: InputEvent) -> bool:
	var click: bool = event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed
	var key: bool = not event.is_echo() and (event.is_action_pressed("ui_accept")
		or (event is InputEventKey and event.pressed and event.keycode == KEY_SPACE))
	if not (click or key) or _is_screen_open() or hud.is_reaction_open() or hud.is_result_open():
		return false
	if not (actions.busy and dice_view.is_waiting()):
		dice_view.dismiss()
		return false
	if click:
		var button: BaseButton = get_viewport().gui_get_hovered_control() as BaseButton
		if button != null and not button.disabled:
			return false
	dice_view.skip()
	return true


## 아군 턴의 키보드 조작을 받을 수 있는지. 연출·반응 확인·결과·정비 화면에서는 잠근다.
func _ally_input_open() -> bool:
	var actor: CombatUnit = turns.current_unit
	return (not waiting_for_start and actor != null and actor.is_ally and not actions.busy and not actions.is_over()
		and not _victory_waiting
		and not hud.is_reaction_open() and not hud.is_question_open() and not hud.is_result_open() and not _is_screen_open())


## 방향 동작(휩쓸기·효시·지각 해일)이 가리키는 방향 칸. 고를 수 있는 칸의 몸통이나 사물을 눌러도 그 칸을 방향으로 고른다.
## 휩쓸기는 주변 칸만, 효시와 지각 해일은 자기 칸이 아닌 아무 칸을 고른다. 고를 수 없는 몸통(자기 자신 등)이 가린 칸은 격자 위치로 고르고,
## 그래도 고를 수 없는 칸이거나 맵 밖이면 호출자가 미리보기만 지운다.
func _facing_at(actor: CombatUnit, local_point: Vector2) -> Vector2i:
	var candidates: Array[CombatUnit] = _units_at_point(local_point)
	var prop: CombatGrid.Prop = map.prop_at_point(local_point)
	var nearby: bool = selection.selected_action == "sweep"
	var can_pick: Callable = func(cell: Vector2i) -> bool:
		return cell != actor.cell and (not nearby or CombatGrid.distance(actor.cell, cell) == 1)
	if not candidates.is_empty() and can_pick.call(candidates[0].cell):
		return candidates[0].cell
	if prop != null and can_pick.call(prop.cell):
		return prop.cell
	var facing: Vector2i = map.surface_to_map(local_point)
	if not actions.grid.is_inside(facing):
		# 낭떠러지 칸은 바닥 타일이 없어 격자 위치로 잡히지 않으므로 고를 수 있는 낭떠러지의 윗면으로 찾는다.
		# 높이 때문에 윗면이 겹쳐도 맵 안 칸이 잡혔으면 그 칸을 방향으로 둔다.
		for pit: Vector2i in actions.grid.pits:
			if can_pick.call(pit) and map.contains_surface(pit, local_point):
				facing = pit
	return facing


## 칸 조준 동작이 가리키는 칸. 유닛의 몸이나 사물을 가리켜도 그 칸이다. 병은 바닥에 까는 것이라 바닥 칸만 본다.
func _aimed_cell_at(local_point: Vector2) -> Vector2i:
	if selection.selected_action not in CombatActionRules.OIL_ACTIONS + CombatActionRules.THROWN_BOTTLES:
		var candidates: Array[CombatUnit] = _units_at_point(local_point)
		if not candidates.is_empty():
			return candidates[0].cell
		var prop: CombatGrid.Prop = map.prop_at_point(local_point)
		if prop != null:
			return prop.cell
	return map.surface_to_map(local_point)


func _unhandled_input(event: InputEvent) -> void:
	if (event is not InputEventMouseButton or not event.pressed
		or event.button_index not in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]):
		return
	if actions.pending_kind == "reflex" and hud.reflex_banner.visible:
		if event.button_index == MOUSE_BUTTON_LEFT:
			var reflex_world: Vector2 = get_canvas_transform().affine_inverse() * event.position
			var reflex_cell: Vector2i = map.surface_to_map(map.to_local(reflex_world))
			if reflex_cell in actions.pending_cells:
				get_viewport().set_input_as_handled()
				hud.hide_reaction()
				_on_reflex_selected(reflex_cell)
		return
	if actions.busy or actions.is_over() or _victory_waiting:
		return
	var world_position: Vector2 = get_canvas_transform().affine_inverse() * event.position
	var local_point: Vector2 = map.to_local(world_position)
	var cell: Vector2i = map.surface_to_map(local_point)
	if waiting_for_start:
		var shown: Array[CombatUnit] = _units_at_point(local_point, true)
		if not shown.is_empty():
			hud.show_unit(shown[0])
			get_viewport().set_input_as_handled()
		return
	var actor: CombatUnit = turns.current_unit
	if actor == null or not actor.is_ally:
		return
	# 점프와 무빙샷은 다른 스킬처럼 좌클릭으로 착지 칸을 고르고 한 번 더 눌러 뛴다.
	if event.button_index == MOUSE_BUTTON_LEFT and selection.takes_landing(actor, actions, cell):
		get_viewport().set_input_as_handled()
		await _run_or_preview(actor, selection.choose_landing(actor, actions, cell))
		return
	selection.begin_field_input(event.button_index == MOUSE_BUTTON_LEFT)
	# 우클릭은 격자 칸의 윗면 마름모로 이동 판정한다.
	if event.button_index == MOUSE_BUTTON_RIGHT:
		get_viewport().set_input_as_handled()
		await _select_move_cell(cell)
		return
	var candidates: Array[CombatUnit] = _units_at_point(local_point)
	var prop: CombatGrid.Prop = map.prop_at_point(local_point)
	var mode: CombatActionRules.TargetMode = CombatActionRules.target_mode(selection.selected_action)
	if mode == CombatActionRules.TargetMode.AIM_CELL:
		get_viewport().set_input_as_handled()
		await _select_aim_cell(_aimed_cell_at(local_point))
		return
	if mode == CombatActionRules.TargetMode.FACING:
		get_viewport().set_input_as_handled()
		var command: CombatSelection.Command = selection.choose_facing(actor, actions, _facing_at(actor, local_point))
		if not command.is_empty():
			await _execute_command(actor, command)
			return
		_update_turn_ui()
		return
	# 윤곽이 보이는 가린 유닛은 동작할 수 있을 때만 앞 사물보다 우선한다.
	var unit_first: bool = not candidates.is_empty() and candidates[0].is_occluded and (
		not candidates[0].is_ally or selection.selected_action == "shove")
	if prop != null and not unit_first and (candidates.is_empty()
			or map.map_to_local(prop.cell).y >= candidates[0].position.y):
		get_viewport().set_input_as_handled()
		var prop_command: CombatSelection.Command = selection.choose_prop(actor, actions, prop)
		if not prop_command.is_empty():
			await _execute_command(actor, prop_command)
			return
		_update_turn_ui()
		return
	if not candidates.is_empty():
		get_viewport().set_input_as_handled()
		var unit_command: CombatSelection.Command = selection.choose_unit(actor, actions, candidates[0])
		if not unit_command.is_empty():
			await _execute_command(actor, unit_command)
			return
		_update_turn_ui()
		return
	selection.cancel_field_selection()
	_update_turn_ui()


## 칸 조준 동작(기름병 던지기, 장난스러운 화살, 폭죽 화살). 한 번 눌러 범위를 보고, 같은 칸을 다시 누르면 실행한다.
func _select_aim_cell(cell: Vector2i) -> void:
	var actor: CombatUnit = turns.current_unit
	var command: CombatSelection.Command = selection.choose_aim(actor, actions, cell)
	if not command.is_empty():
		await _execute_command(actor, command)
		return
	_update_turn_ui()


func _select_move_cell(cell: Vector2i) -> void:
	var actor: CombatUnit = turns.current_unit
	await _run_or_preview(actor, selection.choose_move(actor, actions, cell))


## 확정한 명령이면 실행하고, 아직 고르는 중이면 미리보기를 갱신한다.
func _run_or_preview(actor: CombatUnit, command: CombatSelection.Command) -> void:
	if not command.is_empty():
		await _execute_command(actor, command)
		return
	_update_turn_ui()


## 집중이 끝나는 명령은 한 번 묻고, 확인하면 집중을 끝내고 실행한다. 취소하면 고른 스킬만 남는다.
func _execute_command(actor: CombatUnit, command: CombatSelection.Command) -> void:
	var breaks: Array[Array] = actions.concentration_breaks(actor, command)
	if not breaks.is_empty() and command.ended_concentrations.is_empty():
		_asked_command = command
		hud.ask_concentration(actor, command.action, breaks)
		_update_turn_ui()
		return
	var generation: int = map.revision
	var moves: bool = command.kind in [CombatSelection.Command.Kind.MOVE, CombatSelection.Command.Kind.JUMP, CombatSelection.Command.Kind.MOVING_SHOT]
	if moves:
		move_undo.begin()
	hud.prop_tag.clear()
	map.clear_aim()
	var executed: bool = await actions.execute_command(actor, command)
	if generation != map.revision:
		return
	if moves and executed:
		move_undo.finish(actor)
	match command.kind:
		CombatSelection.Command.Kind.MOVE, CombatSelection.Command.Kind.JUMP, CombatSelection.Command.Kind.MOVING_SHOT:
			if executed:
				selection.finish_execution()
		CombatSelection.Command.Kind.SELF, CombatSelection.Command.Kind.AIM, CombatSelection.Command.Kind.FACING, CombatSelection.Command.Kind.PROP, CombatSelection.Command.Kind.TARGET:
			selection.finish_execution()
			selection.offer_moving_shot(actor, turns.current_unit)
		CombatSelection.Command.Kind.STAND_UP, CombatSelection.Command.Kind.END_CONCENTRATION, CombatSelection.Command.Kind.EXTEND_CONCENTRATION:
			pass
	if executed and actor.is_ally:
		tutorial.command_done(actor, command)
	_update_turn_ui()


func preview_enemy(target: CombatUnit) -> bool:
	if (turns.current_unit == null or not turns.current_unit.is_ally
		or target not in units or target.is_ally or target.hit_points <= 0):
		return false
	selection.preview_unit(target)
	_update_turn_ui()
	return true


func _on_actions_changed() -> void:
	_save_pending = true
	if actions.is_over():
		sounds.stop_ambient()
	if actions.is_over() and actions.is_victory():
		tutorial.battle_won()
		var monster_count: int = 0
		for unit: CombatUnit in units:
			if unit.can_drop_extra_reward():
				monster_count += 1
		# 전투 주사위로 굴려 이어하기가 마지막 공격을 다시 해도 드랍이 바뀌지 않는다.
		progress.record_victory(loot, monster_count, actions.dice, actions.floor_loot.picked, party)
	_update_turn_ui()


## 승리 창에 이번 전투로 얻은 것을 보인다.
func _show_gains() -> void:
	var items: Array[Texture2D] = []
	if not actions.is_victory() or progress.graduated:
		hud.show_gains(0, items)
		return
	for item: Dictionary in progress.rewards:
		items.append(ItemCell.icon(loot, item))
	var grown: Array[CombatUnit] = []
	if not progress.is_final_stage():
		grown = party
	hud.show_gains(progress.stage_gold(), items, grown)


## 마지막 적 처치 시 슬로우모션(#799)과 사라짐 애니메이션·짧은 여운(#728)을 기다린 뒤 승리 화면과 승리곡을 연다.
func _begin_victory_wait(last_enemy: CombatUnit = null) -> void:
	_victory_revision += 1
	var revision: int = _victory_revision
	_victory_waiting = true
	_last_kill_slowmo = true
	_last_kill_slowmo_left = LAST_KILL_SLOWMO_DURATION
	_sync_time_scale()
	# 마지막 일격을 카메라가 잠깐 비춘다(#1044). 화면 흔들림을 끈 설정과 이어하기 재실행에서는 하지 않는다.
	if last_enemy != null and GameSettings.shake_enabled and not _replaying():
		camera.glance_at(last_enemy, maxf(0.0, LAST_KILL_SLOWMO_DURATION - CombatCamera.TURN_FOCUS_TIME))
	var victory_timer: SceneTreeTimer = get_tree().create_timer(
		CombatHitEffects.down_duration() + VICTORY_DELAY, false)
	while _last_kill_slowmo and is_inside_tree() and revision == _victory_revision:
		await get_tree().process_frame
	if not is_inside_tree() or revision != _victory_revision:
		return
	_sync_time_scale()
	if not _replaying():
		_victory_hop()
	if victory_timer.time_left > 0.0:
		await victory_timer.timeout
	if not is_inside_tree() or revision != _victory_revision:
		return
	_victory_waiting = false
	_update_turn_ui()


## 남은 아군이 제자리에서 작게 한 번 뛴다(#1044). 기존 프레임과 그림 높이만 쓴다. 판정과 칸은 바꾸지 않는다.
func _victory_hop() -> void:
	var rise: float = CombatPresentation.duration(VICTORY_HOP_TIME)
	for unit: CombatUnit in units:
		if not unit.is_ally or unit.hit_points <= 0 or not unit.visible:
			continue
		var tween: Tween = unit.create_tween()
		tween.tween_property(unit, "body_offset_y", -VICTORY_HOP_HEIGHT, rise).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		tween.tween_property(unit, "body_offset_y", 0.0, rise).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)


## 보스가 있는 전투를 시작할 때 카메라가 보스를 비추고 지금 쓰는 표시 이름으로 이름표를 잠깐 띄운다(#1044).
## 아군 입력은 막지 않는다. 적이 먼저 행동하면 첫 행동 전 멈춤이 비추기가 끝날 때까지 기다린다. 이어하기 재실행에서는 하지 않는다.
func _show_boss_intro() -> void:
	var boss: CombatUnit = _boss_to_introduce()
	if boss == null:
		return
	# 화면 흔들림을 끈 설정에서는 카메라를 옮기지 않고 이름표와 소리만 낸다.
	if GameSettings.shake_enabled:
		camera.glance_at(boss, BOSS_INTRO_HOLD)
	presentation.show_nameplate(boss, boss.get_display_name(), BOSS_INTRO_HOLD)
	sounds.play_boss_intro(turns.current_unit)


func _boss_to_introduce() -> CombatUnit:
	if not _replaying():
		for unit: CombatUnit in units:
			if unit.is_boss() and unit.hit_points > 0:
				return unit
	return null


func _cancel_victory_wait() -> void:
	_victory_revision += 1
	_victory_waiting = false
	_victory_held = false
	_last_kill_slowmo = false
	_last_kill_slowmo_left = 0.0
	_sync_time_scale()


## 화면에 맞는 배경음을 고른다(#629). 거점과 정비는 차분한 곡, 끝난 전투는 승리·패배 곡(승리 연출 대기 중에는 전투 곡 유지, #728), 그 밖은 전투 곡이다.
func _sync_music() -> void:
	if _is_screen_open():
		GameMusic.play(get_tree(), GameMusic.CALM)
	elif actions.is_over() and not _victory_waiting:
		GameMusic.play(get_tree(), GameMusic.VICTORY if actions.is_victory() else GameMusic.DEFEAT)
	else:
		GameMusic.play(get_tree(), GameMusic.BATTLE)


func _on_turn_changed() -> void:
	_save_pending = true
	selection.reset()
	_update_turn_ui()


## 발밑 칸 표시와 카메라가 따라가는 행동 유닛. 전투 시작 전·전투 끝·전투 불능이면 null이다.
func _acting_unit() -> CombatUnit:
	var unit: CombatUnit = _skip_shown if _skip_shown != null else turns.current_unit
	if unit == null or unit.hit_points <= 0 or waiting_for_start or actions.is_over():
		return null
	return unit


## 행동 유닛이 선 칸에 발밑 표시를 둔다(#516 1절). 전투 시작 전·전투 끝·전투 불능이면 숨긴다.
func _refresh_turn_tile() -> void:
	var unit: CombatUnit = _acting_unit()
	if unit == null:
		_turn_tile_unit = null
		map.show_turn_tile(Vector2i(-1, -1), false)
		return
	map.show_turn_tile(unit.cell, unit != _turn_tile_unit)
	_turn_tile_unit = unit


## 카메라가 따라갈 행동 유닛을 알린다(#516 2절). 유닛이나 순환이 바뀔 때만 카메라가 새로 시작한다.
func _refresh_camera_follow() -> void:
	camera.top_covered = tutorial.covered_top()
	camera.follow_turn(_acting_unit(), turns.round_number, units)


## 행동 유닛의 정보 창이 덮는 자리를 카메라에 알린다. 다른 유닛을 가리키는 동안에는 화면이 움직이지 않게 그대로 둔다.
func _refresh_camera_card() -> void:
	if hud.shows(_acting_unit()):
		camera.card = hud.card_rect()


## 팝업 자리를 정하기 전에 남은 턴 이동을 잰다. 턴 시작 화상·독 팝업은 화면 갱신보다 먼저 떠서 여기서 먼저 따라가기를 알린다.
func _camera_shift() -> Vector2:
	if _acting_unit() != null:
		_refresh_camera_follow()
	return camera.turn_shift()


## 이동·점프 한 칸이 도착하면 행동 유닛의 표시를 도착한 칸으로 옮긴다. 나타남은 다시 돌리지 않는다.
func _follow_turn_tile(unit: CombatUnit, cell: Vector2i) -> void:
	if unit == _turn_tile_unit:
		map.show_turn_tile(cell, false)


## work 안에서 요청된 화면 갱신을 끝에 한 번만 한다. work 안에 await를 두지 않는다(갱신이 늦어진다).
func _batch_turn_ui(work: Callable) -> void:
	_ui_batch += 1
	work.call()
	_ui_batch -= 1
	if _ui_batch == 0 and _ui_dirty:
		_update_turn_ui()


## 연출하는 동안에는 지금 모습 그대로 두고 누르지만 못하게 해, 이어 걸을 때 버튼이 깜빡이지 않게 한다.
func _refresh_undo() -> void:
	if actions.busy:
		hud.undo_button.disabled = true
	elif _ally_input_open():
		hud.show_undo(move_undo.can_undo(turns.current_unit), move_undo.is_locked(turns.current_unit))
	else:
		hud.show_undo(false, false)


func _update_turn_ui() -> void:
	if _ui_batch > 0:
		_ui_dirty = true
		return
	_ui_dirty = false
	_threat_cache.clear()
	if _facing_kept and selection.selected_action not in CombatActionRules.FREE_FACING_ACTIONS:
		_facing_kept = false
		selection.set_hover_cell(Vector2i(-1, -1), actions)
		map.point_at(Vector2i(-1, -1))
	var preview: CombatSelection.Preview = selection.build_preview(
		turns.current_unit, actions, units,
		not waiting_for_start and not _is_screen_open() and not actions.is_over() and _skip_shown == null)
	for unit: CombatUnit in units:
		if not unit.is_moving and not presentation.is_gliding(unit):
			map.place_unit(unit, unit.cell)
		unit.visible = unit.hit_points > 0
		unit.is_selected = unit == (_skip_shown if _skip_shown != null else turns.current_unit)
		unit.is_previewed = unit in preview.previewed_units
		unit.queue_redraw()
	# 마지막 아군은 파티 유닛이다. 소환수는 사라질 수 있어 적 턴의 스킬 칸 표시에 쓰지 않는다.
	if turns.current_unit != null and turns.current_unit.is_ally and not turns.current_unit.is_summon():
		_last_ally = turns.current_unit
	var can_act: bool = actions.has_available_action(turns.current_unit)
	if turns.current_unit != _hover_turn_unit:
		_hover_turn_unit = turns.current_unit
		_drop_unit_hover()
	hud.refresh(turns, can_act)
	hud.show_gold(loot.gold)
	movement_cells.assign(preview.movement_cells)
	attack_reach_cells.assign(preview.attack_reach_cells)
	action_range_cells.assign(preview.action_range_cells)
	# 경로는 움직일 유닛의 칸에서 시작한다. 돌썰매처럼 다른 아군을 옮길 때도 그 유닛의 잔상을 세운다.
	var ghost: CombatUnit = null
	if not preview.path.is_empty():
		ghost = actions.grid.unit_at(preview.origin)
		if ghost == null:
			ghost = turns.current_unit
	map.show_movement(preview.movement_cells, preview.attack_reach_cells, preview.path, preview.origin,
		preview.warning_cells, preview.action_range_cells, ghost)
	_reach_stand = preview.stand_reach.stand
	map.show_stand_reach(preview.stand_reach.cells, preview.stand_reach.target_cells(),
		_reach_stand if selection.preview_path.is_empty() else Vector2i(-1, -1))
	map.show_grounds(actions.get_grounds())
	map.show_trees(actions.grid.trees)
	map.show_floor_loot(actions.floor_loot.drops, loot)
	map.show_props(actions.get_props(), preview.preview_prop, preview.blocked_props)
	# 공격하는 동안에는 곧 바뀔 옛 숫자를 띄워 두지 않는다.
	hud.show_prop_durability(null if actions.busy else preview.preview_prop, map, units)
	# 행동 중(이동 칸마다 등)에는 위협 범위를 그대로 두고, 행동이 끝나는 갱신에서 한 번 계산한다(#840).
	# 위험한 칸은 갈 수 있는 칸에 붙어 있어 움직이는 동안에는 지운다.
	map.pit_rims.show_hidden(CombatPitRims.hints_for(selection.selected_action))
	if actions.busy:
		map.show_threat_counts({})
	else:
		_refresh_body_hover()
		_refresh_threat()
		# 이동 중 지나가는 칸이 아니라 행동이 끝난 자리로 팔랑크스 켜짐을 판정한다(#1024).
		presentation.refresh_phalanx()
	_refresh_turn_tile()
	_refresh_camera_follow()
	var marked: Array[CombatUnit] = []
	if not actions.is_over():
		marked = units
	edge_marks.units = marked
	map.reveal_units(units)
	# 가림 판정은 방금 그린 사물 위치를 사용한다.
	for unit: CombatUnit in units:
		unit.is_occluded = map.body_occluded(unit)
		unit.is_cover_blocked = unit in preview.blocked_units
	_refresh_cover_hover()
	_hover_place()
	if preview.preview_target != null:
		hud.show_attack_preview(preview.preview_target, preview.attack_preview)
	elif not preview.wave_pushes.is_empty():
		map.show_wave_pushes(preview.wave_pushes)
	elif preview.rock_roll != null:
		map.show_rock_roll(preview.preview_prop.cell, preview.rock_roll)
	elif preview.inspected_unit != null:
		hud.show_unit(preview.inspected_unit)
	hud.refresh_actions(actions, "" if selection.is_default_mode() else preview.selected_action, _last_ally)
	hud.set_staging(waiting_for_start)
	_refresh_undo()
	hud.set_aiming(_is_aiming())
	_note_danger(preview)
	hud.show_move_mode(preview.show_move_mode)
	if not preview.target_note.is_empty():
		hud.show_target_note(preview.note)
	hud.show_chances(preview.chances)
	hud.show_push_results(preview.unit_notes, preview.stun_chances)
	if actions.is_over() and not _victory_waiting:
		hud.show_outcome(actions.is_victory())
		if not _is_screen_open():
			_show_gains()
			dice_view.dismiss()
			hud.show_result(actions.is_victory(), progress.graduated, _enemy_turn_running or actions.busy, _fallen_party(),
				_gave_up_round if _gave_up else actions.resolution.fallen_round)
			# 졸업처럼 결과 화면이 뜨는 순간 지운다. 여기서 끄고 다시 켜도 끝난 런을 되돌릴 수 없다 (#1164).
			if _is_run_lost():
				_delete_ended_save()
	tutorial.sync(preview)
	# 이어하기는 장면을 연 뒤에 정비 화면을 다시 열므로, 그 프레임이 끝난 마지막 상태로 곡을 고른다.
	_sync_music.call_deferred()
	queue_redraw()
	turn_ui_updated.emit()
