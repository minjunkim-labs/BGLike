class_name CombatTutorial
extends Node
## 첫 전투 따라 하기 안내의 진행(#1095). 문구·순서·조건 값은 `TutorialContent`가 가진다.
## 조작을 막지 않는다. 플레이어가 한 일만 보고 그 단계를 끝난 것으로 적는다.
## 본 것은 설정 파일에만 남겨 게임 저장 형식(`GameSave.FORMAT_VERSION`)을 바꾸지 않는다.

## `건너뛰기`를 눌러 단계를 모두 끝냈다. 전투 화면이 다시 그려 비쳐 보이던 건물을 되돌린다.
signal skipped

const NO_CELL: Vector2i = Vector2i(-1, -1)

var overlay: TutorialOverlay = TutorialOverlay.new()
var _turns: CombatTurns
var _actions: CombatActions
var _selection: CombatSelection
var _map: CombatMap
var _hud: CombatTurnHud
## 아군 조작을 받을 수 있는지 알려 주는 전투 화면의 함수.
var _input_open: Callable

var _first_stage: bool = false
var _seen: Dictionary[String, bool] = {}
## 지금 보이는 단계. 없으면 빈 문자열이다.
var _step: String = ""
## 마지막으로 단계를 보인 유닛 턴. 그 턴에는 `second_ally` 안내가 필요 없다.
var _guided_turn: String = ""
## 이번에 연 전투에서 아군이 `턴 종료`를 눌렀는지. 그 아군이 쓰러지거나 순서가 바뀌어도 남는다.
var _ally_turn_ended: bool = false
## 유닛 턴마다 고른 한 줄 안내. 키는 라운드와 유닛이다. 한 턴에 하나만 보이고 그 턴이 끝날 때까지 남는다.
var _turn_hints: Dictionary[String, String] = {}
## 이동 단계에서 권하는 칸과 그 칸을 고른 전장 상태. 갈 수 있는 칸을 모두 훑는 계산이라 상태가 바뀔 때만 다시 고른다.
var _advice: Vector2i = NO_CELL
var _advice_key: Array = []


func bind(turns: CombatTurns, actions: CombatActions, selection: CombatSelection, map: CombatMap,
		hud: CombatTurnHud, input_open: Callable) -> void:
	_turns = turns
	_actions = actions
	_selection = selection
	_map = map
	_hud = hud
	_input_open = input_open
	hud.add_child(overlay)
	overlay.skip_requested.connect(skip)


## 새 스테이지나 이어하기로 전투를 열 때 부른다.
func begin_stage(first_stage: bool) -> void:
	_first_stage = first_stage
	_seen.clear()
	for id: String in GameSettings.tutorial_seen():
		_seen[id] = true
	_step = ""
	_guided_turn = ""
	_ally_turn_ended = false
	_turn_hints.clear()
	_advice_key = []
	overlay.hide_all()


func current_step() -> String:
	return _step


func is_seen(id: String) -> bool:
	return _seen.has(id)


## 화면 갱신(`_update_turn_ui`)마다 지금 보일 안내를 다시 고른다.
func sync() -> void:
	var actor: CombatUnit = _turns.current_unit
	if not _input_open.call():
		_step = ""
		overlay.hide_all()
		return
	_step = _pick_step(actor)
	if not _step.is_empty():
		_guided_turn = _turn_key(actor)
		var number: int = TutorialContent.STEPS.find(_step) + 1
		overlay.show_step("%d/%d %s" % [number, TutorialContent.STEPS.size(), TutorialContent.STEP_TITLES[_step]],
			_step_text(actor))
		overlay.set_spots(_step_spots(actor))
		if not overlay.spots().is_empty() and overlay.spots()[0].diamond:
			_map.fade_in_front_of(_target_cell(actor))
		return
	var hint: String = _pick_hint(actor)
	if hint.is_empty():
		overlay.hide_all()
	else:
		overlay.show_hint(hint)


## 아군 명령 하나를 실행한 뒤.
func command_done(actor: CombatUnit, command: CombatSelection.Command) -> void:
	match command.kind:
		CombatSelection.Command.Kind.MOVE, CombatSelection.Command.Kind.JUMP, CombatSelection.Command.Kind.MOVING_SHOT:
			_finish_step(TutorialContent.MOVE)
		CombatSelection.Command.Kind.STAND_UP:
			pass
		_:
			var basic: bool = command.action in ["attack", CombatActionRules.basic_attack(actor)]
			_finish_step(TutorialContent.ATTACK if basic else TutorialContent.SKILL)


## 아군이 `턴 종료`를 누를 때, 턴이 넘어가기 전에 부른다.
func turn_ending() -> void:
	_ally_turn_ended = true
	_finish_step(TutorialContent.END_TURN)


## 1-1을 이기면 남은 단계도 끝난 것으로 본다. 지면 못 끝낸 단계를 다시 할 때 보인다.
func battle_won() -> void:
	if _first_stage:
		for step: String in TutorialContent.STEPS:
			_finish_step(step)


func skip() -> void:
	for step: String in TutorialContent.STEPS:
		_finish_step(step)
	_mark(TutorialContent.SECOND_ALLY)
	skipped.emit()


func _finish_step(step: String) -> void:
	if _first_stage:
		_mark(step)


func _mark(id: String) -> void:
	if is_seen(id):
		return
	_seen[id] = true
	# 스위치가 꺼진 검사·장면 직접 실행은 사용자의 설정 파일을 건드리지 않는다.
	if GameSave.autosave:
		GameSettings.mark_tutorial_seen(id)


## 카메라와 버튼이 움직여도 밝은 구멍이 따라간다.
func _process(_delta: float) -> void:
	if not _step.is_empty() and overlay.panel.visible:
		overlay.set_spots(_step_spots(_turns.current_unit))


## 끝내지 않은 단계 가운데 지금 할 수 있는 첫 단계. 할 수 없는 단계는 건너뛰고 할 수 있는 턴에 다시 보인다.
func _pick_step(actor: CombatUnit) -> String:
	if not _first_stage or _turns.round_number > TutorialContent.LAST_ROUND:
		return ""
	for step: String in TutorialContent.STEPS:
		if not is_seen(step) and _can_do(step, actor):
			return step
	return ""


func _can_do(step: String, actor: CombatUnit) -> bool:
	match step:
		TutorialContent.MOVE:
			return _advised_cell(actor) != NO_CELL
		TutorialContent.ATTACK:
			return _practice_prop(actor, actor.cell) != null or _practice_enemy(actor) != null
		TutorialContent.SKILL:
			var skill: String = _practice_skill(actor)
			return (not skill.is_empty() and _hud.action_button(skill).visible and _actions.can_use(actor, skill)
				and (not _aims_self(skill) or _actions.can_aim(actor, skill, actor.cell)))
	return true


func _practice_skill(actor: CombatUnit) -> String:
	return TutorialContent.PRACTICE_SKILLS.get(actor.kind, "")


## 버튼을 고른 뒤 자신의 칸을 눌러야 하는 스킬인지(돌갑옷).
func _aims_self(skill: String) -> bool:
	return CombatActionRules.target_mode(skill) == CombatActionRules.TargetMode.AIM_CELL


## from에서 기본 공격으로 칠 수 있는 연습 상대. 없으면 null이다.
func _practice_prop(actor: CombatUnit, from: Vector2i) -> CombatGrid.Prop:
	for prop: CombatGrid.Prop in _actions.get_props():
		if prop.kind == TutorialContent.PRACTICE_PROP and _can_hit_prop(actor, prop, from):
			return prop
	return null


func _practice_enemy(actor: CombatUnit) -> CombatUnit:
	for unit: CombatUnit in _actions.units:
		if _can_hit_unit(actor, unit):
			return unit
	return null


func _can_hit_prop(actor: CombatUnit, prop: CombatGrid.Prop, from: Vector2i) -> bool:
	var action: String = CombatActionRules.basic_attack(actor)
	return (_actions.props.can_attack(actor, prop, action, from)
		and (not _aims_self(action) or _actions.can_aim(actor, action, prop.cell, from)))


func _can_hit_unit(actor: CombatUnit, unit: CombatUnit) -> bool:
	if unit.is_ally or unit.hit_points <= 0 or unit.stealthed:
		return false
	var action: String = CombatActionRules.basic_attack(actor)
	if _aims_self(action):
		return _actions.can_aim(actor, action, unit.cell) and CombatActionRules.is_ready(actor, action)
	return _actions.can_target(actor, unit, action)


## 플레이어가 기본 공격으로 고른 대상(유닛이나 오브젝트). 한 번 더 눌러도 공격할 수 없는 대상이면 null이다.
func _picked_target(actor: CombatUnit) -> Object:
	if not _is_basic_selected(actor):
		return null
	for unit: CombatUnit in _actions.units:
		if (unit == _selection.preview_target or unit.cell == _selection.preview_cell) and _can_hit_unit(actor, unit):
			return unit
	for prop: CombatGrid.Prop in _actions.get_props():
		if ((prop == _selection.preview_prop or prop.cell == _selection.preview_cell)
				and _can_hit_prop(actor, prop, actor.cell)):
			return prop
	return null


## 기본 공격을 고른 상태인지. 마법사는 스킬 바의 쐐기돌도 기본 공격이다.
func _is_basic_selected(actor: CombatUnit) -> bool:
	return _selection.selected_action in ["attack", CombatActionRules.basic_attack(actor)]


## 이동 단계에서 권하는 칸. 연습 상대를 칠 수 있고, 가려지지 않고, 가까운 칸이 먼저다.
## 물 칸과 기회 공격을 받는 길은 권하지 않는다.
func _advised_cell(actor: CombatUnit) -> Vector2i:
	var key: Array = [actor, actor.movement_left, _turns.round_number]
	for unit: CombatUnit in _actions.units:
		key.append([unit.cell, unit.hit_points > 0, unit.reaction_left])
	for prop: CombatGrid.Prop in _actions.get_props():
		key.append(prop.cell)
	if key == _advice_key:
		return _advice
	_advice_key = key
	_advice = NO_CELL
	var best: int = -1000000
	var costs: Dictionary[Vector2i, int] = _actions.reachable_cells(actor)
	for cell: Vector2i in costs:
		if cell in _actions.grid.water_cells or not _actions.move_reactors(actor, _actions.grid.path_to(actor, cell)).is_empty():
			continue
		# 한 칸은 이동했다는 느낌이 약하고 멀면 길이 복잡하다. 두 칸쯤이 알아보기 쉽다.
		var score: int = -absi(costs[cell] - 2) * 10
		if _practice_prop(actor, cell) != null:
			score += 1000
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
		if score > best:
			best = score
			_advice = cell
	return _advice


func _step_text(actor: CombatUnit) -> String:
	match _step:
		TutorialContent.MOVE:
			return TutorialContent.MOVE_FIRST if _selection.preview_path.is_empty() else TutorialContent.MOVE_AGAIN
		TutorialContent.ATTACK:
			if _picked_target(actor) != null:
				return TutorialContent.ATTACK_AGAIN
			return TutorialContent.CRATE_FIRST if _practice_prop(actor, actor.cell) != null else TutorialContent.ENEMY_FIRST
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
	if _selection.action_explicit and not (_is_basic_selected(actor)
			or (_step == TutorialContent.SKILL and _selection.selected_action == skill)):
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
				spots.append(_cell_spot(prop.cell, true, _map.prop_marker(prop)))
			spots.append(_cell_spot(actor.cell, false, actor))
			# 고른 대상의 피해·명중률이 적힌 곳도 함께 밝힌다.
			if _hud.preview_label.is_visible_in_tree() and not _hud.preview_label.text.is_empty():
				spots.append(_control_spot(_hud.preview_label, false))
		TutorialContent.SKILL:
			if _selection.selected_action == skill and _aims_self(skill):
				spots.append(_cell_spot(actor.cell, true, actor))
			else:
				spots.append(_control_spot(_hud.action_button(skill)))
		TutorialContent.END_TURN:
			spots.append(_control_spot(_hud.end_button))
	# 눌러야 할 곳이 화면 밖이거나 HUD에 가렸으면 막 없이 문구만 보인다.
	if spots[0].diamond and _is_covered(spots[0].rect.get_center()):
		spots.clear()
	return spots


## 공격 단계에서 밝힐 대상(유닛이나 오브젝트). 플레이어가 고른 것이 먼저, 그다음 연습 상대, 칠 수 있는 적 순서다.
func _attack_target(actor: CombatUnit) -> Object:
	var picked: Object = _picked_target(actor)
	if picked != null:
		return picked
	var prop: CombatGrid.Prop = _practice_prop(actor, actor.cell)
	return prop if prop != null else _practice_enemy(actor)


## 지금 단계에서 눌러야 할 맵 칸. 건물이 앞을 가리면 그 건물을 비쳐 보이게 한다.
func _target_cell(actor: CombatUnit) -> Vector2i:
	match _step:
		TutorialContent.MOVE:
			return _advised_cell(actor) if _selection.preview_path.is_empty() else _selection.preview_cell
		TutorialContent.ATTACK:
			var target: Object = _attack_target(actor)
			return target.get("cell") if target != null else actor.cell
	return actor.cell


func _is_covered(point: Vector2) -> bool:
	if not Rect2(Vector2.ZERO, overlay.size).has_point(point) or overlay.panel.get_rect().has_point(point):
		return true
	for panel: Rect2 in _hud.feedback_obstacles():
		if panel.has_point(point):
			return true
	return false


func _cell_spot(cell: Vector2i, pressed_here: bool, holder: Node2D = null) -> TutorialOverlay.Spot:
	var spot: TutorialOverlay.Spot = TutorialOverlay.Spot.new()
	var to_screen: Transform2D = _map.get_global_transform_with_canvas()
	var tile: Vector2 = Vector2(_map.tile_set.tile_size) * to_screen.get_scale()
	spot.rect = Rect2((to_screen * _map.map_to_surface(cell) - tile / 2.0).round(), tile)
	spot.diamond = true
	spot.pressed_here = pressed_here
	spot.art = holder.get_node_or_null("Sprite") as Node2D if holder != null else null
	return spot


func _control_spot(control: Control, pressed_here: bool = true) -> TutorialOverlay.Spot:
	var spot: TutorialOverlay.Spot = TutorialOverlay.Spot.new()
	spot.rect = control.get_global_rect().grow(1.0)
	spot.pressed_here = pressed_here
	return spot


func _turn_key(actor: CombatUnit) -> String:
	return "%d:%d" % [_turns.round_number, actor.get_instance_id()]


func _pick_hint(actor: CombatUnit) -> String:
	var key: String = _turn_key(actor)
	if not _turn_hints.has(key):
		for id: String in TutorialContent.HINT_ORDER:
			if not is_seen(id) and _hint_applies(id, actor):
				_mark(id)
				_turn_hints[key] = (TutorialContent.HINTS[id] % actor.get_short_name()
					if id == TutorialContent.SECOND_ALLY else TutorialContent.HINTS[id])
				break
	return _turn_hints.get(key, "")


func _hint_applies(id: String, actor: CombatUnit) -> bool:
	match id:
		TutorialContent.SECOND_ALLY:
			return (_first_stage and _turns.round_number == 1 and _guided_turn != _turn_key(actor)
				and (_ally_turn_ended or _other_ally_went(actor)))
	return false


## 턴 순서로 본, 이번 라운드에 다른 아군이 이미 턴을 마쳤는지. 저장을 불러온 뒤에 쓴다.
func _other_ally_went(actor: CombatUnit) -> bool:
	for group: Array in _turns.get_turn_groups():
		if actor in group:
			return group.any(func(unit: CombatUnit) -> bool: return unit != actor and _turns.is_turn_finished(unit))
		if (group[0] as CombatUnit).is_ally:
			return true
	return false
