class_name CombatTutorial
extends Node
## 첫 전투 따라 하기 안내와 처음 만날 때 한 줄 안내의 진행(#1095). 문구·순서·조건 값은 `TutorialContent`가 가진다.
## 조작을 막지 않는다. 플레이어가 한 일만 보고 그 단계를 끝난 것으로 적는다.
## 본 것은 설정 파일에만 남겨 게임 저장 형식(`GameSave.FORMAT_VERSION`)을 바꾸지 않는다.

## `건너뛰기`를 눌러 단계를 모두 끝냈다. 전투 화면이 다시 그려 비쳐 보이던 건물을 되돌린다.
signal skipped
## 조작할 수 있는 동안 설정에서 튜토리얼을 끄거나 켰다. 전투 화면이 카메라와 비쳐 보이던 건물까지 다시 맞춘다.
signal switched

const NO_CELL: Vector2i = Vector2i(-1, -1)
## 카메라가 행동 유닛을 두지 않을 위쪽 높이(논리 px). 단계 안내 창의 아래 끝 96에 HP 바가 들 자리를 더했다.
const COVERED_TOP: float = 104.0
## 한 줄 안내 창은 윗줄이 없어 아래 끝이 76이다.
const HINT_COVERED_TOP: float = 84.0
## CombatTurnHud.RESOURCE_COLORS에서 보조 행동의 순서. 연습 스킬은 모두 보조 행동이다.
const BONUS_RESOURCE: int = 1

var overlay: TutorialOverlay = TutorialOverlay.new()
var _turns: CombatTurns
var _actions: CombatActions
var _selection: CombatSelection
var _map: CombatMap
var _hud: CombatTurnHud
var _dice_view: CombatDiceRollView
## 아군 조작을 받을 수 있는지 알려 주는 전투 화면의 함수.
var _input_open: Callable
## `전투 시작`을 기다리는 전투 준비 화면인지 알려 주는 전투 화면의 함수.
var _staging: Callable

var _first_stage: bool = false
var _seen: Dictionary[String, bool] = {}
## 마지막으로 읽은 `GameSettings.tutorial_revision`.
var _revision: int = 0
## 단계를 건너뛰어, 다음 아군 턴에 끄는 곳을 알릴 차례인지.
var _tell_switch: bool = false
## 이번 전투에서 단계를 직접 끝까지 해, 이제 스스로 싸울 차례임을 알릴지.
var _tell_free: bool = false
## 지금 보이는 단계. 없으면 빈 문자열이다.
var _step: String = ""
## 유닛 턴마다 고른 한 줄 안내의 이름. 키는 라운드와 유닛이다. 한 턴에 하나만 보이고 그 턴이 끝날 때까지 남는다.
var _turn_hints: Dictionary[String, String] = {}
## 이번 전투에서 한 줄로 알린, 해 보지 않은 단계. 1-1에서는 본 것으로 적지 않아 지고 다시 하면 단계부터 보인다.
var _told_steps: Dictionary[String, bool] = {}
var _reacting: bool = false
## 이번 턴의 이동으로 이동 단계를 끝낸 유닛. 그 이동을 취소하면 다시 안내한다.
var _move_learner: CombatUnit = null
## 주사위가 떠 있어 한 줄 안내를 미뤘다. 사라지면 다시 고른다.
var _waits_for_dice: bool = false
## 미리보기에서 읽은 조건.
var _path_warned: bool = false
var _roll_biased: bool = false
## 지금 겨눈 공격에 유리도 불리도 없는지. 앞서 띄운 불리 안내가 눈앞의 명중률과 어긋나지 않게 감출 때 읽는다.
var _roll_plain: bool = false
## 불리한 까닭이 바로 옆의 적인지. 유리·불리 안내를 고를 때 읽는다.
var _roll_near_enemy: bool = false
## 이동 단계에서 권할 칸을 권하는 순서로 늘어놓은 것과 그때의 전장 상태. 갈 수 있는 칸을 모두 훑는 계산이라 상태가 바뀔 때만 다시 고른다.
var _advice: Array[Vector2i] = []
var _advice_key: Array = []
## 앞을 가린 장식을 비쳐 보이게 해 둔 칸.
var _revealed_cell: Vector2i = NO_CELL


func bind(turns: CombatTurns, actions: CombatActions, selection: CombatSelection, map: CombatMap,
		hud: CombatTurnHud, dice_view: CombatDiceRollView, input_open: Callable, staging: Callable) -> void:
	_turns = turns
	_actions = actions
	_selection = selection
	_map = map
	_hud = hud
	_dice_view = dice_view
	_input_open = input_open
	_staging = staging
	hud.add_child(overlay)
	# 결과 창과 그 어두운 막은 안내보다 위에 있어야 한다.
	hud.move_child(overlay, hud.get_node("Result").get_index())
	overlay.skip_requested.connect(skip)
	hud.aim_tag.obstacles = _aim_tag_obstacles
	hud.prop_tag.obstacles = _aim_tag_obstacles
	hud.unit_tip_obstacles = _aim_tag_obstacles
	# 안내 창은 주사위가 떠 있는 동안 숨으므로(_refresh, _process) 고정 패널만 피한다.
	dice_view.obstacles = hud.panel_rects


## 명중률 이름표와 맵 설명이 피할 자리. 고정 패널에 안내 창을 더한다.
func _aim_tag_obstacles() -> Array[Rect2]:
	var panels: Array[Rect2] = _hud.panel_rects()
	if overlay.panel.is_visible_in_tree():
		panels.append(overlay.panel.get_global_rect())
	return panels


## 새 스테이지나 이어하기로 전투를 열 때 부른다.
func begin_stage(first_stage: bool) -> void:
	_first_stage = first_stage
	_read_seen()
	_tell_switch = false
	_tell_free = false
	_step = ""
	_turn_hints.clear()
	_told_steps.clear()
	_advice_key = []
	_reacting = false
	_move_learner = null
	overlay.hide_all()


func _read_seen() -> void:
	_revision = GameSettings.tutorial_revision
	_seen.clear()
	for id: String in GameSettings.tutorial_seen():
		_seen[id] = true


func current_step() -> String:
	return _step


## 튜토리얼을 껐으면 모두 본 것으로 친다. 끈 동안 한 일은 적지 않는다.
func is_seen(id: String) -> bool:
	return not GameSettings.tutorial_enabled or _seen.has(id)


## 화면 갱신(`_update_turn_ui`)마다 지금 보일 안내를 다시 고른다.
func sync(preview: CombatSelection.Preview) -> void:
	_path_warned = not preview.warning_cells.is_empty()
	_read_roll(preview)
	_refresh()


## 안내 창이 덮을 위쪽 높이(논리 px). 카메라가 행동 유닛을 그 아래에 두어 창에 가리지 않게 한다. 안내가 없으면 0이다.
func covered_top() -> float:
	var actor: CombatUnit = _turns.current_unit
	if actor == null or not actor.is_ally:
		return 0.0
	if _first_stage and _turns.round_number <= TutorialContent.LAST_ROUND and not TutorialContent.STEPS.all(is_seen):
		return COVERED_TOP
	return HINT_COVERED_TOP if _due_hint(actor) in TutorialContent.TURN_START_HINTS else 0.0


## `전투 시작`을 눌렀다.
func battle_started() -> void:
	_finish_step(TutorialContent.GOAL)


## 아군 명령 하나를 실행한 뒤.
func command_done(actor: CombatUnit, command: CombatSelection.Command) -> void:
	match command.kind:
		CombatSelection.Command.Kind.MOVE, CombatSelection.Command.Kind.JUMP, CombatSelection.Command.Kind.MOVING_SHOT:
			if not is_seen(TutorialContent.MOVE):
				_move_learner = actor
			_finish_step(TutorialContent.MOVE)
		CombatSelection.Command.Kind.STAND_UP:
			pass
		_:
			var basic: bool = command.action in ["attack", CombatActionRules.basic_attack(actor)]
			_finish_step(TutorialContent.ATTACK if basic else TutorialContent.SKILL)


## 이동을 취소했다. 이동 단계를 끝낸 이동까지 모두 취소해 제자리면 그 단계부터 다시 안내한다.
func move_undone(actor: CombatUnit) -> void:
	if actor == _move_learner and _first_stage and actor.movement_left == actor.get_movement():
		_move_learner = null
		_seen.erase(TutorialContent.MOVE)


## 아군이 `턴 종료`를 누를 때, 턴이 넘어가기 전에 부른다.
func turn_ending() -> void:
	_move_learner = null
	_finish_step(TutorialContent.END_TURN)


## 1-1을 이기면 다음 1-1부터 지금 배치로 연다(#900). 해 보지 않은 이동·공격·스킬은 다음 전투에서 한 줄로 알리고(`_is_missed`), 나머지 단계는 끝낸다.
func battle_won() -> void:
	if _first_stage:
		for step: String in TutorialContent.STEPS:
			if step not in TutorialContent.HINT_ORDER:
				_finish_step(step)
		_tell_free = false
		if GameSave.autosave:
			GameSettings.mark_first_stage_won()


func skip() -> void:
	_move_learner = null
	for step: String in TutorialContent.STEPS:
		_finish_step(step)
	_tell_free = false
	# 남은 안내까지 끄고 싶은 사람에게 끄는 곳을 알린다. 전투 준비 화면에서 건너뛰었으면 첫 아군 턴에 보인다.
	_tell_switch = true
	skipped.emit()


## 반응을 쓸지 묻는 창이 열렸다. 처음이면 그 창 안에 설명 한 줄을 더하고, 물음이 끝날 때까지 다른 안내를 걷는다.
func reaction_opened() -> void:
	if is_seen(TutorialContent.REACTION):
		return
	_mark(TutorialContent.REACTION)
	_hud.explain_reaction(TutorialContent.HINTS[TutorialContent.REACTION])
	_reacting = true
	_refresh()


func reaction_closed() -> void:
	if _reacting:
		_reacting = false
		_refresh()


func _finish_step(step: String) -> void:
	var had_steps: bool = not TutorialContent.STEPS.all(is_seen)
	_mark(step)
	if _first_stage:
		_tell_free = _tell_free or had_steps and TutorialContent.STEPS.all(is_seen)


func _mark(id: String) -> void:
	if is_seen(id):
		return
	_seen[id] = true
	# 스위치가 꺼진 검사·장면 직접 실행은 사용자의 설정 파일을 건드리지 않는다.
	if GameSave.autosave:
		GameSettings.mark_tutorial_seen(id)


func _refresh() -> void:
	_waits_for_dice = false
	if _reacting:
		_step = ""
		overlay.hide_all()
		return
	if _shows_goal():
		_step = TutorialContent.GOAL
		overlay.show_step(TutorialContent.GOAL_TITLE, [], TutorialContent.GOAL_TEXT)
		overlay.set_spots(_goal_spots())
		return
	var actor: CombatUnit = _turns.current_unit
	if not _input_open.call():
		_step = ""
		overlay.hide_all()
		return
	_step = _pick_step(actor)
	if not _step.is_empty():
		if _dice_view.visible:
			# 방금 굴린 결과를 읽을 때까지 안내 창이 덮지 않는다. 사라지면 `_process`가 다시 보인다.
			overlay.hide_all()
			return
		overlay.show_step("", _turn_chips(actor), _step_text(actor))
		# 방금 `reveal_units`가 장식을 되돌려 두었다.
		_revealed_cell = NO_CELL
		_light_spots(actor)
		return
	if _dice_view.visible:
		# 단계 안내처럼 한 줄 안내도 굴림 결과가 사라진 뒤에 보인다. 그 전에 뜨면 판정 창과 자리를 다툰다.
		overlay.hide_all()
		_waits_for_dice = true
		return
	var hint: String = _pick_hint(actor)
	if hint.is_empty() or (hint == TutorialContent.ROLL_MODE and _roll_plain):
		overlay.hide_all()
	else:
		overlay.show_hint(TutorialContent.ROLL_NEAR if hint == TutorialContent.ROLL_MODE and _roll_near_enemy else TutorialContent.HINTS[hint])


## 카메라와 버튼이 움직여도 밝은 구멍과 테두리가 따라간다.
func _process(_delta: float) -> void:
	if _revision != GameSettings.tutorial_revision:
		# 일시정지 메뉴의 설정이나 도움말에서 튜토리얼을 끄거나 다시 켰다.
		_read_seen()
		_turn_hints.clear()
		_tell_switch = false
		if _input_open.call():
			switched.emit()
		else:
			_refresh()
		return
	if _step.is_empty():
		if _dice_view.visible:
			_waits_for_dice = _waits_for_dice or overlay.panel.visible
			overlay.hide_all()
			return
		if _waits_for_dice:
			_refresh()
		return
	if _step == TutorialContent.GOAL:
		if _shows_goal():
			overlay.set_spots(_goal_spots())
		else:
			_refresh()
	elif not _input_open.call() or _dice_view.visible:
		# 명령을 실행하거나 주사위 결과가 떠 있는 동안에는 화면 갱신이 없어도 막과 문구를 걷는다. 끝나면 다시 보인다.
		overlay.hide_all()
	elif overlay.panel.visible:
		_light_spots(_turns.current_unit)
	else:
		_refresh()


## 1-1의 전투 준비 화면에서 이기는 조건을 보인다. 조작을 이미 배운 사람에게는 새로 보이지 않는다.
func _shows_goal() -> bool:
	return (_first_stage and _staging.call() and not is_seen(TutorialContent.GOAL)
		and not is_seen(TutorialContent.MOVE))


## `전투 시작` 버튼과 쓰러뜨릴 적들.
func _goal_spots() -> Array[TutorialOverlay.Spot]:
	var spots: Array[TutorialOverlay.Spot] = [_control_spot(_hud.start_button)]
	for unit: CombatUnit in _actions.units:
		if not unit.is_ally and unit.hit_points > 0:
			var spot: TutorialOverlay.Spot = _cell_spot(unit.cell, false, unit)
			if not _is_covered(_drawn_rect(spot)):
				spots.append(spot)
	return spots


## 이번 턴에 남은 이동과 행동. 지금 단계가 쓰는 칸에 테두리를 두른다.
func _turn_chips(actor: CombatUnit) -> Array[TutorialOverlay.Chip]:
	return [
		TutorialOverlay.Chip.new("%s %d" % [TutorialContent.MOVE_NAME, actor.movement_left], TutorialOverlay.MOVE_CHIP,
			actor.movement_left > 0, _step == TutorialContent.MOVE),
		TutorialOverlay.Chip.new(TutorialContent.ACTION_NAME, 0, actor.action_left > 0, _step == TutorialContent.ATTACK),
		TutorialOverlay.Chip.new(TutorialContent.BONUS_NAME, BONUS_RESOURCE, actor.bonus_action_left > 0, _step == TutorialContent.SKILL),
	]


## 누를 곳을 밝히고 그 칸을 가리는 앞쪽 장식을 비쳐 보이게 한다.
func _light_spots(actor: CombatUnit) -> void:
	overlay.set_spots(_step_spots(actor))
	if _step == TutorialContent.MOVE and _selection.preview_path.is_empty() and not _picks_landing() and not _other_action_chosen(actor):
		overlay.set_message(TutorialContent.MOVE_ANYWHERE if overlay.spots().is_empty() else TutorialContent.MOVE_FIRST)
	elif _step == TutorialContent.ATTACK:
		# 화면을 옮기면 보이는 상대가 거미에서 상자로 바뀔 수 있다. 문구도 밝힌 상대를 따라간다.
		overlay.set_message(_step_text(actor))
	var on_map: bool = not overlay.spots().is_empty() and overlay.spots()[0].diamond
	var cell: Vector2i = _target_cell(actor) if on_map else NO_CELL
	if cell == _revealed_cell:
		return
	_revealed_cell = cell
	if on_map:
		_map.fade_in_front_of(cell)
	else:
		_map.restore_faded()


## 끝내지 않은 단계 가운데 지금 할 수 있는 첫 단계. 할 수 없는 단계는 건너뛰고 할 수 있는 턴에 다시 보인다.
func _pick_step(actor: CombatUnit) -> String:
	if not _first_stage or _turns.round_number > TutorialContent.LAST_ROUND:
		return ""
	# 안내보다 먼저 적을 겨눴으면 그 공격을 이어서 알린다. 이동은 그다음에 알린다.
	if not is_seen(TutorialContent.ATTACK) and _picked_target(actor) != null and _can_do(TutorialContent.ATTACK, actor):
		return TutorialContent.ATTACK
	for step: String in TutorialContent.STEPS:
		if step != TutorialContent.GOAL and not is_seen(step) and _can_do(step, actor):
			return step
	return ""


func _can_do(step: String, actor: CombatUnit) -> bool:
	match step:
		TutorialContent.MOVE:
			return _advised_cell(actor) != NO_CELL
		TutorialContent.ATTACK:
			return _attack_target(actor) != null
		TutorialContent.SKILL:
			var skill: String = _practice_skill(actor)
			return (not skill.is_empty() and _hud.action_button(skill).visible and _actions.can_use(actor, skill)
				and (not _aims_self(skill) or _actions.can_aim(actor, skill, actor.cell)))
	return true


func _practice_skill(actor: CombatUnit) -> String:
	return TutorialContent.PRACTICE_SKILLS.get(actor.kind, "")


## 버튼을 고른 뒤 자신의 칸을 눌러야 하는 스킬인지(모래갑옷).
func _aims_self(skill: String) -> bool:
	return CombatActionRules.target_mode(skill) == CombatActionRules.TargetMode.AIM_CELL


## from에서 기본 공격으로 칠 수 있는 연습 상대. 없으면 null이다.
func _practice_prop(actor: CombatUnit, from: Vector2i) -> CombatGrid.Prop:
	for prop: CombatGrid.Prop in _actions.get_props():
		if prop.kind == TutorialContent.PRACTICE_PROP and _can_hit_prop(actor, prop, from):
			return prop
	return null


## from에서 기본 공격으로 칠 수 있는 가장 가까운 적. 카메라가 가까운 적부터 화면에 담는다. 없으면 null이다.
func _practice_enemy(actor: CombatUnit, from: Vector2i, in_sight: bool = false) -> CombatUnit:
	var nearest: CombatUnit = null
	for unit: CombatUnit in _actions.units:
		if (_can_hit_unit(actor, unit, from)
				and (nearest == null or CombatGrid.distance(from, unit.cell) < CombatGrid.distance(from, nearest.cell))
				and not (in_sight and _is_covered(Rect2(_cell_rect(unit.cell).get_center(), Vector2.ONE)))):
			nearest = unit
	return nearest


func _can_hit_prop(actor: CombatUnit, prop: CombatGrid.Prop, from: Vector2i) -> bool:
	var action: String = CombatActionRules.basic_attack(actor)
	return (_actions.props.can_attack(actor, prop, action, from)
		and (not _aims_self(action) or _actions.can_aim(actor, action, prop.cell, from)))


func _can_hit_unit(actor: CombatUnit, unit: CombatUnit, from: Vector2i) -> bool:
	if unit.is_ally or unit.hit_points <= 0 or unit.stealthed:
		return false
	var action: String = CombatActionRules.basic_attack(actor)
	if _aims_self(action):
		return _actions.can_aim(actor, action, unit.cell, from) and CombatActionRules.is_ready(actor, action)
	return _actions.can_target(actor, unit, action, from)


## 플레이어가 기본 공격으로 고른 대상(유닛이나 오브젝트). 한 번 더 눌러도 공격할 수 없는 대상이면 null이다.
func _picked_target(actor: CombatUnit) -> Object:
	if not _is_basic_selected(actor):
		return null
	for unit: CombatUnit in _actions.units:
		if (unit == _selection.preview_target or unit.cell == _selection.preview_cell) and _can_hit_unit(actor, unit, actor.cell):
			return unit
	for prop: CombatGrid.Prop in _actions.get_props():
		if ((prop == _selection.preview_prop or prop.cell == _selection.preview_cell)
				and _can_hit_prop(actor, prop, actor.cell)):
			return prop
	return null


## 기본 공격을 고른 상태인지. 마법사는 스킬 바의 쐐기돌도 기본 공격이다.
func _is_basic_selected(actor: CombatUnit) -> bool:
	return _selection.selected_action in ["attack", CombatActionRules.basic_attack(actor)]


## 이동 단계에서 권하는 칸. 화면 밖이거나 안내 창·HUD에 가린 칸은 다음 후보로 넘긴다. 모두 가렸으면 첫 후보다.
func _advised_cell(actor: CombatUnit) -> Vector2i:
	var cells: Array[Vector2i] = _advised_cells(actor)
	for cell: Vector2i in cells:
		if not _is_covered(_cell_rect(cell)):
			return cell
	return NO_CELL if cells.is_empty() else cells[0]


## 이동할 칸을 권하는 순서로 늘어놓는다. 적이나 연습 상자를 칠 수 있고, 가려지지 않고, 가까운 칸이 먼저다.
## 멀리 쏘는 유닛에게는 적을 칠 수 있는 칸 가운데 적들과 가장 먼 칸을 권한다. 앞으로 나가면 먼저 맞는다.
## 물 칸과 기회 공격을 받는 길은 권하지 않는다.
func _advised_cells(actor: CombatUnit) -> Array[Vector2i]:
	var key: Array = [actor, actor.movement_left, actor.action_left, actor.disengaged, actor.stealthed, _turns.round_number,
		CombatActionRules.is_ready(actor, CombatActionRules.basic_attack(actor))]
	for unit: CombatUnit in _actions.units:
		key.append([unit.cell, unit.hit_points > 0, unit.reaction_left])
	for prop: CombatGrid.Prop in _actions.get_props():
		key.append(prop.cell)
	if key == _advice_key:
		return _advice
	_advice_key = key
	_advice.clear()
	var scores: Dictionary[Vector2i, int] = {}
	var costs: Dictionary[Vector2i, int] = _actions.reachable_cells(actor)
	for cell: Vector2i in costs:
		if cell in _actions.grid.water_cells or not _actions.move_reactors(actor, _actions.grid.path_to(actor, cell)).is_empty():
			continue
		# 한 칸은 이동했다는 느낌이 약하고 멀면 길이 복잡하다. 두 칸쯤이 알아보기 쉽다.
		var score: int = -absi(costs[cell] - 2) * 10
		if _practice_enemy(actor, cell) != null:
			score += 1000
			if actor.is_ranged_attack():
				score += _nearest_enemy_distance(cell) * 40
		elif _practice_prop(actor, cell) != null:
			score += 500
		if _map.occludes(cell, _map.map_to_surface(cell)):
			score -= 200
		for unit: CombatUnit in _actions.units:
			if unit.hit_points <= 0:
				continue
			# 화면에서 유닛 바로 뒤인 칸은 몸에 가리고, 다른 아군 곁은 그림이 겹쳐 덜 권한다. 적과는 먼 쪽을 조금 더 권한다.
			var gap: Vector2i = unit.cell - cell
			if gap == Vector2i.ONE:
				score -= 100
			elif unit.is_ally and unit != actor and maxi(absi(gap.x), absi(gap.y)) <= 1:
				score -= 30
			elif not unit.is_ally:
				score += mini(CombatGrid.distance(cell, unit.cell), 9)
		scores[cell] = score
		_advice.append(cell)
	# 점수가 같으면 가까운 칸부터 훑은 순서를 지킨다(`sort_custom`은 안정 정렬이 아니다).
	var found: Dictionary[Vector2i, int] = {}
	for index: int in range(_advice.size()):
		found[_advice[index]] = index
	_advice.sort_custom(func(left: Vector2i, right: Vector2i) -> bool:
		return scores[left] > scores[right] if scores[left] != scores[right] else found[left] < found[right])
	return _advice


func _nearest_enemy_distance(cell: Vector2i) -> int:
	var nearest: int = 99
	for unit: CombatUnit in _actions.units:
		if not unit.is_ally and unit.hit_points > 0:
			nearest = mini(nearest, CombatGrid.distance(cell, unit.cell))
	return nearest


## 지금 단계의 조작이 아닌 다른 동작을 골라 두었는지. 이동 단계에서는 적을 겨눈 것도 그렇다.
func _other_action_chosen(actor: CombatUnit) -> bool:
	if _step == TutorialContent.MOVE and _picked_target(actor) != null:
		return true
	return _selection.action_explicit and not (_is_basic_selected(actor)
		or (_step == TutorialContent.SKILL and _selection.selected_action == _practice_skill(actor)))


## 점프나 무빙샷의 착지 칸을 고르는 중인지. 착지는 좌클릭으로 정하므로, 걷기의 우클릭 안내를 따르면 고른 도약이 풀린다.
func _picks_landing() -> bool:
	return _selection.selected_action in ["jump", "moving_shot"]


## 안내와 다른 동작을 골랐을 때 그 동작을 쓰는 법. 단계는 무엇을 쓰든 끝나므로 되돌아오라고 하지 않는다.
func _chosen_action_text(actor: CombatUnit) -> String:
	if _picked_target(actor) != null:
		return TutorialContent.ATTACK_AGAIN
	if _selection.preview_target != null or _selection.preview_prop != null or _selection.preview_cell != NO_CELL \
			or not _selection.preview_path.is_empty():
		return TutorialContent.SKILL_ON_SELF_AGAIN
	match CombatActionRules.target_mode(_selection.selected_action):
		CombatActionRules.TargetMode.SELF, CombatActionRules.TargetMode.NONE:
			return TutorialContent.SKILL_AGAIN
		CombatActionRules.TargetMode.TARGET_UNIT:
			var action: String = _selection.selected_action
			return (TutorialContent.AIM_UNIT if _actions.units.any(func(unit: CombatUnit) -> bool: return _actions.can_target(actor, unit, action))
				else TutorialContent.NO_TARGET)
	return TutorialContent.AIM_CELL


func _step_text(actor: CombatUnit) -> String:
	if _step in [TutorialContent.MOVE, TutorialContent.ATTACK, TutorialContent.SKILL] and _other_action_chosen(actor):
		return _chosen_action_text(actor)
	match _step:
		TutorialContent.MOVE:
			if _picks_landing():
				return _chosen_action_text(actor)
			return TutorialContent.MOVE_FIRST if _selection.preview_path.is_empty() else TutorialContent.MOVE_AGAIN
		TutorialContent.ATTACK:
			if _picked_target(actor) != null:
				var aimed: CombatUnit = _picked_target(actor) as CombatUnit
				if aimed == null:
					return TutorialContent.ATTACK_AGAIN
				var ability: CombatUnit.Ability = CombatActionRules.hit_ability(actor, CombatActionRules.basic_attack(actor))
				return TutorialContent.ATTACK_ROLL % [actor.get_ability_sides(ability), aimed.get_armor_class()]
			return TutorialContent.ENEMY_FIRST if _attack_target(actor) is CombatUnit else TutorialContent.CRATE_FIRST
		TutorialContent.SKILL:
			var skill: String = _practice_skill(actor)
			if _selection.selected_action != skill:
				return TutorialContent.SKILL_FIRST
			if not _aims_self(skill):
				return TutorialContent.SKILL_AGAIN
			return (TutorialContent.SKILL_ON_SELF_AGAIN if _selection.preview_cell == actor.cell
				else TutorialContent.SKILL_ON_SELF % actor.get_short_name())
	return TutorialContent.END_TURN_TEXT


func _step_spots(actor: CombatUnit) -> Array[TutorialOverlay.Spot]:
	var spots: Array[TutorialOverlay.Spot] = []
	if actor == null:
		return spots
	var skill: String = _practice_skill(actor)
	# 다른 동작을 고른 동안에는 그 조작이 보이게 막을 걷는다.
	if _other_action_chosen(actor):
		return spots
	match _step:
		TutorialContent.MOVE:
			spots.append(_cell_spot(_target_cell(actor), true))
			spots.append(_cell_spot(actor.cell, false, actor))
		TutorialContent.ATTACK:
			var target: Object = _attack_target(actor)
			if target is CombatUnit:
				spots.append(_cell_spot((target as CombatUnit).cell, true, target as CombatUnit))
			elif target != null:
				var prop: CombatGrid.Prop = target as CombatGrid.Prop
				var spot: TutorialOverlay.Spot = _cell_spot(prop.cell, true, _map.prop_marker(prop))
				if _hud.prop_tag.visible:
					# 화살표는 물체 위에 뜬 내구도 이름표보다 위에 둔다.
					spot.arrow_rise = _hud.prop_tag.size.y
				spots.append(spot)
				if _hud.prop_tag.visible:
					spots.append(_control_spot(_hud.prop_tag, false))
			spots.append(_cell_spot(actor.cell, false, actor))
			# 고른 적의 명중률이 적힌 이름표와 AC가 적힌 칸도 함께 밝힌다.
			if _hud.aim_tag.visible:
				spots.append(_control_spot(_hud.aim_tag, false))
				if _picked_target(actor) is CombatUnit:
					spots.append(_control_spot(_hud.get_node("UnitDetails/UnitPanel") as Control, false))
			elif _hud.preview_label.is_visible_in_tree() and not _hud.preview_label.text.is_empty():
				spots.append(_control_spot(_hud.preview_label, false))
		TutorialContent.SKILL:
			if _selection.selected_action == skill and _aims_self(skill):
				spots.append(_cell_spot(actor.cell, true, actor))
			else:
				var button: TutorialOverlay.Spot = _skill_spot(skill)
				# 한 번 누르면 스킬 설명이 이름표 바로 위까지 내려와 화살표와 겹친다.
				button.arrow = _selection.selected_action != skill
				spots.append(button)
				# 안내 창의 `보조 행동` 칸과 같은 이름표도 밝혀, 이 버튼이 무엇을 쓰는지 보인다.
				var tab: TutorialOverlay.Spot = TutorialOverlay.Spot.new()
				tab.rect = _hud.dock_tab_rect(BONUS_RESOURCE)
				if tab.rect.has_area():
					spots.append(tab)
		TutorialContent.END_TURN:
			spots.append(_control_spot(_hud.end_button))
	# 눌러야 할 곳이 화면 밖이거나 HUD에 가렸으면 막 없이 문구만 보인다.
	if spots[0].diamond and _is_covered(Rect2(spots[0].rect.get_center(), Vector2.ONE)):
		spots.clear()
	# 막은 HUD보다 위에 그리므로, HUD에 걸린 유닛은 밝히지 않는다. 밝히면 그 창 위에 유닛 그림이 덧그려진다.
	return spots.filter(func(spot: TutorialOverlay.Spot) -> bool:
		return spot.pressed_here or not spot.diamond or not _is_covered(_drawn_rect(spot)))


## 칸 위에 선 유닛 몸통의 화면 사각형. 몸통은 칸 폭의 절반쯤이고 키는 칸 폭과 비슷하다.
func _drawn_rect(spot: TutorialOverlay.Spot) -> Rect2:
	var width: float = spot.rect.size.x
	return Rect2(spot.rect.get_center().x - width / 4.0, spot.rect.end.y - width, width / 2.0, width)


## 공격 단계에서 밝힐 대상(유닛이나 오브젝트). 플레이어가 고른 것이 먼저, 그다음 칠 수 있는 적, 연습 상자 순서다. 상자는 반드시 맞아 명중률을 배울 수 없다.
func _attack_target(actor: CombatUnit) -> Object:
	var picked: Object = _picked_target(actor)
	if picked != null:
		return picked
	# 화면에 보이는 상대가 먼저다. 모두 가렸으면 문구만이라도 맞게 말한다.
	for target: Object in [_practice_enemy(actor, actor.cell, true), _practice_prop(actor, actor.cell)]:
		if target != null:
			return target
	return _practice_enemy(actor, actor.cell)


## 지금 단계에서 눌러야 할 맵 칸. 건물이 앞을 가리면 그 건물을 비쳐 보이게 한다.
func _target_cell(actor: CombatUnit) -> Vector2i:
	match _step:
		TutorialContent.MOVE:
			return _advised_cell(actor) if _selection.preview_path.is_empty() else _selection.preview_cell
		TutorialContent.ATTACK:
			var target: Object = _attack_target(actor)
			return target.get("cell") if target != null else actor.cell
	return actor.cell


## 화면 구역이 일부라도 화면 밖이거나 안내 창·HUD에 가렸는지.
func _is_covered(area: Rect2) -> bool:
	if not Rect2(Vector2.ZERO, overlay.size).encloses(area) or overlay.panel.get_rect().intersects(area):
		return true
	return _hud.panel_rects().any(func(panel: Rect2) -> bool: return panel.intersects(area))


## 칸 윗면을 둘러싼 화면 사각형.
func _cell_rect(cell: Vector2i) -> Rect2:
	var to_screen: Transform2D = _map.get_global_transform_with_canvas()
	var tile: Vector2 = Vector2(_map.tile_set.tile_size) * to_screen.get_scale()
	return Rect2((to_screen * _map.map_to_surface(cell) - tile / 2.0).round(), tile)


func _cell_spot(cell: Vector2i, pressed_here: bool, holder: Node2D = null) -> TutorialOverlay.Spot:
	var spot: TutorialOverlay.Spot = TutorialOverlay.Spot.new()
	spot.rect = _cell_rect(cell)
	spot.diamond = true
	spot.pressed_here = pressed_here
	spot.art = holder.get_node_or_null("Sprite") as Node2D if holder != null else null
	return spot


func _control_spot(control: Control, pressed_here: bool = true) -> TutorialOverlay.Spot:
	var spot: TutorialOverlay.Spot = TutorialOverlay.Spot.new()
	spot.rect = control.get_global_rect().grow(1.0)
	spot.pressed_here = pressed_here
	return spot


## 스킬 버튼. 화살표는 버튼 위의 자원 이름표보다 위에 둔다.
func _skill_spot(skill: String) -> TutorialOverlay.Spot:
	var spot: TutorialOverlay.Spot = _control_spot(_hud.action_button(skill))
	spot.arrow_rise = float(CombatTurnHud.DOCK_HEADER_HEIGHT)
	return spot


func _turn_key(actor: CombatUnit) -> String:
	return "%d:%d" % [_turns.round_number, actor.get_instance_id()]


## 이 턴에 보일 한 줄 안내의 이름. 없으면 빈 문자열이다.
func _pick_hint(actor: CombatUnit) -> String:
	var id: String = _due_hint(actor)
	if not id.is_empty():
		if id in TutorialContent.STEPS:
			_told_steps[id] = true
		if not (_first_stage and id in TutorialContent.STEPS):
			_mark(id)
		_turn_hints[_turn_key(actor)] = id
	return id


## 이 턴에 이미 보였거나 지금 보일 한 줄 안내. 본 것으로 적지 않는다.
func _due_hint(actor: CombatUnit) -> String:
	var key: String = _turn_key(actor)
	if _turn_hints.has(key):
		return _turn_hints[key]
	for id: String in TutorialContent.HINT_ORDER:
		if not is_seen(id) and _hint_applies(id, actor):
			return id
	return ""


## 고른 공격의 미리보기에 유리나 불리가 보이는지와 그 까닭. 쐐기돌·재주 화살·휩쓸기는 칸을 겨누지만 맞을 유닛 옆에 유리·불리를 보인다.
func _read_roll(preview: CombatSelection.Preview) -> void:
	var attack: CombatChecks.AttackPreview = preview.attack_preview if preview.preview_target != null else null
	var actor: CombatUnit = _turns.current_unit
	for shown: CombatChecks.AttackPreview in preview.chances.values():
		if attack == null or attack.mode == CombatChecks.RollMode.NORMAL:
			attack = shown
	if attack == null and actor != null and actor.is_ally:
		var aimed: CombatUnit = _picked_target(actor) as CombatUnit
		if aimed != null:
			attack = _actions.grid.attack_preview(actor, aimed, CombatActionRules.basic_attack(actor))
	_roll_biased = attack != null and attack.blocked_reason.is_empty() and attack.mode != CombatChecks.RollMode.NORMAL
	_roll_plain = attack != null and not attack.is_blocked() and attack.mode == CombatChecks.RollMode.NORMAL
	if _roll_biased:
		# 그 턴에 미리보기를 거두어도 안내 문구가 바뀌지 않게, 유리·불리가 보일 때만 새로 읽는다.
		_roll_near_enemy = attack.mode == CombatChecks.RollMode.DISADVANTAGE and tr("주변 적") in attack.reasons


func _hint_applies(id: String, actor: CombatUnit) -> bool:
	if id in TutorialContent.STEPS:
		return (_is_missed() and not _told_steps.has(id) and _can_do(id, actor)
			and (id != TutorialContent.ATTACK or _practice_enemy(actor, actor.cell) != null))
	match id:
		TutorialContent.SWITCH:
			return _tell_switch
		TutorialContent.FREE:
			# 건너뛰었으면 SWITCH가 대신 뜬다.
			return _tell_free
		TutorialContent.OPPORTUNITY:
			return _path_warned
		TutorialContent.ROLL_MODE:
			return _roll_biased
		TutorialContent.DOWNED:
			return _actions.units.any(func(unit: CombatUnit) -> bool: return unit.is_ally and not unit.is_summon() and unit.hit_points <= 0)
		TutorialContent.PIT:
			return _knows_basics() and _can_push_into_pit(actor)
		TutorialContent.ROCK:
			return _knows_basics() and _can_hit_rock(actor)
	return false


## 따라 하기 단계를 보이는 때가 지났는지. 그때까지 해 보지 않은 조작은 화면을 어둡게 하지 않고 한 줄로만 한 번 알린다.
func _is_missed() -> bool:
	return not _first_stage or _turns.round_number > TutorialContent.LAST_ROUND


## 이번 턴에 갈 수 있는 칸에서 적을 낭떠러지로 밀 수 있는지.
func _can_push_into_pit(actor: CombatUnit) -> bool:
	var grid: CombatGrid = _actions.grid
	if grid.pits.is_empty() or actor == null or not _actions.can_use(actor, "shove"):
		return false
	var stands: Array[Vector2i] = _stands(actor)
	return _actions.units.any(func(unit: CombatUnit) -> bool:
		return (not unit.is_ally and unit.hit_points > 0 and not unit.stealthed and not unit.is_push_immune()
			and stands.any(func(from: Vector2i) -> bool:
				return (grid.are_surrounding(from, unit.cell) and grid.pits.has(grid.push_destination(from, unit.cell))
					and not grid.is_corner_blocked(unit.cell, grid.push_destination(from, unit.cell))))))


## 이번 턴에 갈 수 있는 칸에서 바위를 공격할 수 있는지.
func _can_hit_rock(actor: CombatUnit) -> bool:
	if actor == null or actor.action_left <= 0:
		return false
	var rocks: Array = _actions.get_props().filter(func(prop: CombatGrid.Prop) -> bool: return prop.kind == TutorialContent.ROCK)
	return not rocks.is_empty() and _stands(actor).any(func(from: Vector2i) -> bool:
		return rocks.any(func(rock: CombatGrid.Prop) -> bool: return _can_hit_prop(actor, rock, from)))


func _stands(actor: CombatUnit) -> Array[Vector2i]:
	var stands: Array[Vector2i] = [actor.cell]
	stands.append_array(_actions.reachable_cells(actor).keys())
	return stands


## 1-1의 첫 라운드는 이동과 공격을 익히는 데 쓴다. 맵의 다른 것은 그다음에 알린다.
func _knows_basics() -> bool:
	return not _first_stage or _turns.round_number >= TutorialContent.MAP_HINT_ROUND
