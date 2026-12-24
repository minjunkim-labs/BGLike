class_name CombatSelection
extends RefCounted
## 전투 조작의 선택·취소·확정과 미리보기 스냅샷·호버 엄폐 계산.
## 화면 좌표 변환과 비동기 실행·표시는 battle이 맡는다.

## 2클릭 또는 재선택, 혹은 즉시 실행으로 확정된 실행 명령.
const Command = CombatActions.Command


## 직사 기본 공격의 마우스 호버 엄폐 판정 결과.
class CoverHover extends RefCounted:
	var active: bool = false
	var origin: Vector2i = Vector2i(-1, -1)
	var target_cell: Vector2i = Vector2i(-1, -1)
	var result: CombatCover.Result


## 현재 선택 상태와 전투 상태를 바탕으로 계산한 UI·맵 표시용 스냅샷.
class Preview extends RefCounted:
	var selected_action: String = "attack"
	var action_explicit: bool = false
	var movement_cells: Array[Vector2i] = []
	var attack_reach_cells: Array[Vector2i] = []
	var action_range_cells: Array[Vector2i] = []
	var path: Array[Vector2i] = []
	var warning_cells: Array[Vector2i] = []
	var origin: Vector2i = Vector2i.ZERO
	var previewed_units: Array[CombatUnit] = []
	var direct_fire: bool = false
	var blocked_props: Array[CombatGrid.Prop] = []
	var blocked_units: Array[CombatUnit] = []
	var preview_target: CombatUnit
	var attack_preview: CombatChecks.AttackPreview
	## 겨눈 물체. 금색 윤곽을 두르고 상자·바위벽이면 남은 내구도를 적는다. 쐐기돌·바위벽 해제처럼 칸을 겨누는 동작은 그 칸의 물체다.
	var preview_prop: CombatGrid.Prop
	var rock_roll: CombatProps.RockRoll
	var inspected_unit: CombatUnit
	var show_move_mode: bool = false
	var target_note: String = ""
	## 효시로 겨눈 칸. 맵이 origin에서 이 칸 쪽으로 겨눈 선을 그린다. 겨누지 않으면 (-1, -1)이다.
	var aim_line: Vector2i = Vector2i(-1, -1)


var _selected_action: String = "attack"
## 스킬 바에서 동작(기본 공격 포함)을 명시적으로 골랐는지(#761).
## 거짓이면 기본 조작 상태(이동 가능 파랑만)를 보인다.
var _action_explicit: bool = false
## 스킬 바에서 마우스를 올린 동작. 기본 상태에서 이 동작의 도달 윤곽을 미리 보인다(#976).
var _hover_action: String = ""
var _preview_target: CombatUnit
var _preview_prop: CombatGrid.Prop
var _preview_cell: Vector2i = Vector2i(-1, -1)
var _preview_path: Array[Vector2i] = []
## 갈라진 대지에서 가운데 칸(_preview_cell) 옆의 고른 방향 칸. 고르기 전에는 (-1, -1)이다.
var _fissure_facing: Vector2i = Vector2i(-1, -1)
## 바위 썰매에서 고른 아군 칸(_preview_cell)을 옮길 목적지 칸. 고르기 전에는 (-1, -1)이다.
var _sled_destination: Vector2i = Vector2i(-1, -1)
var _inspected_unit: CombatUnit
var _hover_cell: Vector2i = Vector2i(-1, -1)
## 우클릭했지만 벽 모서리 때문에 갈 수 없는 옆 대각선 칸. 그런 칸을 누르지 않았으면 (-1, -1)이다.
var _corner_cell: Vector2i = Vector2i(-1, -1)

var selected_action: String:
	get:
		return _selected_action
var action_explicit: bool:
	get:
		return _action_explicit
var preview_target: CombatUnit:
	get:
		return _preview_target
var preview_prop: CombatGrid.Prop:
	get:
		return _preview_prop
var preview_cell: Vector2i:
	get:
		return _preview_cell
var preview_path: Array[Vector2i]:
	get:
		return _preview_path.duplicate()
var inspected_unit: CombatUnit:
	get:
		return _inspected_unit


func is_default_mode() -> bool:
	return _selected_action == "move" or (_selected_action == "attack" and not _action_explicit)


func reset() -> void:
	_selected_action = "attack"
	_action_explicit = false
	_inspected_unit = null
	clear_preview()


func clear_preview() -> void:
	_preview_target = null
	_preview_prop = null
	_preview_cell = Vector2i(-1, -1)
	_preview_path.clear()
	_fissure_facing = Vector2i(-1, -1)
	_sled_destination = Vector2i(-1, -1)
	_corner_cell = Vector2i(-1, -1)


func cancel_field_selection() -> void:
	if _selected_action == "attack":
		_action_explicit = false
	clear_preview()


func inspect(unit: CombatUnit) -> void:
	if CombatActionRules.target_mode(_selected_action) == CombatActionRules.TargetMode.MOVE:
		_selected_action = "attack"
		_action_explicit = false
	clear_preview()
	_inspected_unit = unit


## 스킬 바 호버 동작을 갱신한다. 바뀌었으면 참을 돌려준다. 빈 문자열은 호버가 끝났다는 뜻이다(#976).
func set_hover_action(action: String) -> bool:
	if action == _hover_action:
		return false
	_hover_action = action
	return true


## 바닥 호버 칸을 갱신한다. 바닥 아이템 표시나 효시의 겨눈 방향이 바뀔 때만 true를 돌려준다.
func set_hover_cell(cell: Vector2i, actions: CombatActions) -> bool:
	if cell == _hover_cell:
		return false
	var affected: bool = (not actions.floor_loot.item_at(_hover_cell).is_empty()
		or not actions.floor_loot.item_at(cell).is_empty()
		or (_selected_action == "whistle" and _preview_cell == Vector2i(-1, -1)))
	_hover_cell = cell
	return affected


## 무빙샷을 쓸 수 있게 되면 선택을 도약으로 바꿔 도착 칸을 보인다(#528).
func offer_moving_shot(actor: CombatUnit, current_unit: CombatUnit) -> void:
	if actor != null and actor.moving_shot_ready and actor == current_unit:
		_selected_action = "moving_shot"
		_action_explicit = true


func begin_field_input(left_click: bool) -> void:
	_inspected_unit = null
	if left_click and CombatActionRules.target_mode(_selected_action) == CombatActionRules.TargetMode.MOVE:
		_selected_action = "attack"
		_action_explicit = false
		clear_preview()


func preview_unit(target: CombatUnit) -> void:
	clear_preview()
	_preview_target = target


func finish_execution() -> void:
	_selected_action = "attack"
	_action_explicit = false


## 동작 바에서 동작을 고른다. 일어나기는 즉시 실행 명령을, 같은 자기 대상 동작 재선택은 실행 명령을 돌려준다.
func choose_action(actor: CombatUnit, actions: CombatActions, action: String) -> Command:
	if actor == null or not actor.is_ally:
		return Command.new()
	if action == "stand_up":
		if not actions.can_stand_up(actor):
			return Command.new()
		_inspected_unit = null
		clear_preview()
		var stand_command: Command = Command.new()
		stand_command.kind = Command.Kind.STAND_UP
		stand_command.action = "stand_up"
		return stand_command
	if not actions.can_use(actor, action):
		return Command.new()
	_inspected_unit = null
	clear_preview()
	if action == _selected_action and CombatActionRules.target_mode(action) == CombatActionRules.TargetMode.SELF:
		var command: Command = Command.new()
		command.kind = Command.Kind.SELF
		command.action = action
		return command
	_selected_action = action
	_action_explicit = true
	return Command.new()


## 우클릭으로 이동·점프·무빙샷 목적지를 고른다. 유효한 같은 칸을 다시 누르면 실행 명령을 돌려준다.
func choose_move(actor: CombatUnit, actions: CombatActions, cell: Vector2i) -> Command:
	var path: Array[Vector2i] = []
	var jumping: bool = _selected_action == "jump"
	# 무빙샷 도약도 점프처럼 착지 칸을 먼저 보고 같은 칸을 다시 우클릭하면 뛴다(#528).
	var leaping: bool = _selected_action == "moving_shot"
	if actor != null and actor.is_ally:
		if leaping:
			if cell in actions.moving_shot_cells(actor):
				path = [cell]
		elif jumping and actions.jump_cells(actor).has(cell):
			path = actions.grid.jump_path(actor, cell)
		elif not jumping and actions.can_move(actor, cell):
			path = actions.grid.path_to(actor, cell)
	if _selected_action not in ["jump", "moving_shot"]:
		_selected_action = "move"
		_action_explicit = false
	var confirmed: bool = not path.is_empty() and not _preview_path.is_empty() and cell == _preview_cell
	clear_preview()
	if confirmed:
		var command: Command = Command.new()
		command.kind = Command.Kind.MOVING_SHOT if leaping else (Command.Kind.JUMP if jumping else Command.Kind.MOVE)
		command.action = _selected_action
		command.cell = cell
		return command
	if not path.is_empty():
		_preview_cell = cell
		_preview_path = path.duplicate()
	elif actor != null and actor.is_ally and actions.grid.is_corner_blocked(actor.cell, cell):
		_corner_cell = cell
	return Command.new()


## 지금 선택으로 대상을 눌렀을 때 쓰는 동작. 공용 `attack`은 직업의 기본 공격(마법사는 쐐기돌)으로 바꾼다(#1002).
func _click_action(actor: CombatUnit) -> String:
	return CombatActionRules.basic_attack(actor) if _selected_action == "attack" else _selected_action


## from_cell(기본은 지금 칸)에서 action으로 unit을 칠 수 있는지. 쐐기돌처럼 칸을 겨누는 기본 공격은 유닛이 선 칸을 본다(#1002).
func _can_hit_unit(actor: CombatUnit, actions: CombatActions, unit: CombatUnit, action: String,
		from_cell: Vector2i = Vector2i(-1, -1)) -> bool:
	if CombatActionRules.target_mode(action) == CombatActionRules.TargetMode.AIM_CELL:
		var after_move: bool = from_cell != Vector2i(-1, -1)
		return (CombatActionRules.is_ready(actor, action, true, after_move)
			and actions.can_aim(actor, action, unit.cell, from_cell))
	return actions.can_target(actor, unit, action, from_cell)


func _aim_command(action: String, cell: Vector2i) -> Command:
	var command: Command = Command.new()
	command.kind = Command.Kind.AIM
	command.action = action
	command.cell = cell
	return command


## 칸 조준 동작(기름병 던지기, 장난스러운 화살, 폭죽 화살). 같은 유효 칸을 다시 누르면 실행 명령을 돌려준다.
func choose_aim(actor: CombatUnit, actions: CombatActions, cell: Vector2i) -> Command:
	var action: String = _selected_action
	if action == "fissure":
		return _choose_fissure(actor, actions, cell)
	if action == "rock_sled":
		return _choose_rock_sled(actor, actions, cell)
	if _select_cell(cell, actions.can_aim(actor, action, cell)):
		clear_preview()
		return _aim_command(action, cell)
	return Command.new()


## 갈라진 대지: 가운데 칸을 고르고, 그 옆 칸을 눌러 방향을 정하고(효시의 방향 고르기와 같음), 같은 옆 칸을 다시 누르면 실행한다.
## 고른 가운데 칸의 옆이 아닌 칸을 누르면 그 칸을 새 가운데 칸으로 본다.
func _choose_fissure(actor: CombatUnit, actions: CombatActions, cell: Vector2i) -> Command:
	var center: Vector2i = _preview_cell
	if center == Vector2i(-1, -1) or (cell - center) not in CombatGrid.DIRECTIONS or not actions.can_aim(actor, "fissure", center):
		clear_preview()
		_preview_cell = cell
		return Command.new()
	if cell == _fissure_facing and actions.fissure_reason(actor, center, cell - center).is_empty():
		clear_preview()
		var command: Command = Command.new()
		command.kind = Command.Kind.AIM
		command.action = "fissure"
		command.cell = center
		command.direction = cell - center
		return command
	_fissure_facing = cell
	return Command.new()


## 바위 썰매: 옮길 아군을 고르고, 목적지 칸을 눌러 길을 보고, 같은 목적지를 다시 누르면 옮긴다.
## 고른 아군의 목적지가 아닌 칸을 누르면 그 칸을 새 대상 칸으로 본다.
func _choose_rock_sled(actor: CombatUnit, actions: CombatActions, cell: Vector2i) -> Command:
	var target: CombatUnit = _sled_target(actor, actions)
	if target == null or cell not in actions.rock_sled_destinations(target):
		clear_preview()
		_preview_cell = cell
		return Command.new()
	if cell == _sled_destination:
		var origin: Vector2i = _preview_cell
		clear_preview()
		var command: Command = Command.new()
		command.kind = Command.Kind.AIM
		command.action = "rock_sled"
		command.cell = origin
		command.destination = cell
		return command
	_sled_destination = cell
	return Command.new()


## 바위 썰매로 고른 아군. 고른 칸이 옮길 수 있는 아군 칸이 아니면 null이다.
func _sled_target(actor: CombatUnit, actions: CombatActions) -> CombatUnit:
	if actor == null or not actions.can_aim(actor, "rock_sled", _preview_cell):
		return null
	return actions.grid.unit_at(_preview_cell)


## 방향 동작. 휩쓸기는 주변 8칸 중 하나를, 효시는 자기 칸이 아닌 맵 안 아무 칸을 누르고, 같은 칸을 다시 누르면 실행 명령을 돌려준다.
func choose_facing(actor: CombatUnit, actions: CombatActions, facing: Vector2i) -> Command:
	var action: String = _selected_action
	if (actor == null or facing == actor.cell or not actions.grid.is_inside(facing)
			or (action == "sweep" and CombatGrid.distance(actor.cell, facing) != 1)):
		clear_preview()
		return Command.new()
	if _select_cell(facing, _can_face(actor, actions, action, facing)):
		clear_preview()
		var command: Command = Command.new()
		command.kind = Command.Kind.FACING
		command.action = action
		command.cell = facing
		return command
	return Command.new()


## 환경 오브젝트 좌클릭. 직사 기본 공격이 엄폐에 막히면 미리보기 없이 해제한다(#358).
func choose_prop(actor: CombatUnit, actions: CombatActions, prop: CombatGrid.Prop) -> Command:
	if _selected_action == "attack" and actions.cover_for_prop(actor, prop, "attack").blocked:
		clear_preview()
		return Command.new()
	var action: String = _click_action(actor)
	var aims_cell: bool = CombatActionRules.target_mode(action) == CombatActionRules.TargetMode.AIM_CELL
	var can_execute: bool = (_selected_action == "attack" and actions.can_attack_prop(actor, prop, action)
		and (not aims_cell or actions.can_aim(actor, action, prop.cell)))
	if prop == _preview_prop and can_execute:
		clear_preview()
		if aims_cell:
			return _aim_command(action, prop.cell)
		var command: Command = Command.new()
		command.kind = Command.Kind.PROP
		command.action = action
		command.prop = prop
		return command
	clear_preview()
	_preview_prop = prop
	return Command.new()


## 유닛 좌클릭. 아군(밀치기 제외)이나 직사 엄폐 대상은 미리보기 없이 해제한다(#358).
func choose_unit(actor: CombatUnit, actions: CombatActions, unit: CombatUnit) -> Command:
	if unit.is_ally and _selected_action != "shove":
		clear_preview()
		return Command.new()
	if actions.cover_for_unit(actor, unit, _selected_action).blocked:
		clear_preview()
		return Command.new()
	var action: String = _click_action(actor)
	if unit == _preview_target and _can_hit_unit(actor, actions, unit, action):
		clear_preview()
		if CombatActionRules.target_mode(action) == CombatActionRules.TargetMode.AIM_CELL:
			return _aim_command(action, unit.cell)
		var command: Command = Command.new()
		command.kind = Command.Kind.TARGET
		command.action = action
		command.target = unit
		return command
	preview_unit(unit)
	return Command.new()


## 현재 선택이 아군의 직사 기본 공격 상태인지 돌려준다.
func is_direct_fire_active(actor: CombatUnit) -> bool:
	return (actor != null and actor.is_ally and CombatCover.is_direct_fire(actor, _selected_action))


## 직사 기본 공격 중 마우스가 올라간 적 유닛이나 환경 오브젝트의 엄폐 판정을 돌려준다.
func evaluate_cover_hover(actor: CombatUnit, actions: CombatActions, units: Array[CombatUnit],
		hovered_unit: CombatUnit, hovered_prop: CombatGrid.Prop) -> CoverHover:
	var hover: CoverHover = CoverHover.new()
	if not is_direct_fire_active(actor):
		return hover
	if (hovered_unit != null and hovered_unit in units and hovered_unit.hit_points > 0
			and not hovered_unit.is_ally and not hovered_unit.stealthed
			and actions.grid.in_range(actor.cell, hovered_unit.cell, actor.get_attack_range())):
		hover.active = true
		hover.origin = actor.cell
		hover.target_cell = hovered_unit.cell
		hover.result = actions.cover_for_unit(actor, hovered_unit, _selected_action)
		return hover
	if (_selected_action == "attack" and hovered_prop != null and hovered_prop in actions.grid.props and hovered_prop.hit_points > 0
			and actions.grid.in_range(actor.cell, hovered_prop.cell, actor.get_attack_range())):
		hover.active = true
		hover.origin = actor.cell
		hover.target_cell = hovered_prop.cell
		hover.result = actions.cover_for_prop(actor, hovered_prop, "attack")
		return hover
	return hover


## 현재 선택과 전투 상태로 맵 강조·엄폐 차단·미리보기 안내 스냅샷을 계산한다.
func build_preview(actor: CombatUnit, actions: CombatActions, units: Array[CombatUnit],
		direct_fire_open: bool = true) -> Preview:
	_discard_stale_references(actions)
	var snapshot: Preview = Preview.new()
	snapshot.selected_action = _selected_action
	snapshot.action_explicit = _action_explicit
	var mode: CombatActionRules.TargetMode = CombatActionRules.target_mode(_selected_action)
	var facing: Vector2i = _facing_cell(actor, actions)
	var facing_preview: bool = facing != Vector2i(-1, -1)
	var sweep_targets: Array[CombatUnit] = []
	if facing_preview:
		sweep_targets = (actions.sweep_targets(actor, facing) if _selected_action == "sweep"
			else actions.whistle_targets(actor, facing))
	var vine_targets: Array[CombatUnit] = []
	if _selected_action == "vine_pull" and actor != null and actor.is_ally:
		vine_targets = actions.vine_pull_targets(actor)
	for unit: CombatUnit in units:
		if (unit == _preview_target
				or (not _preview_path.is_empty() and _can_hit_unit(actor, actions, unit, CombatActionRules.basic_attack(actor), _preview_cell))
				or unit in sweep_targets or unit in vine_targets):
			snapshot.previewed_units.append(unit)
	_fill_highlights(snapshot, actor, actions, mode, facing, direct_fire_open)
	_fill_cover_blocks(snapshot, actor, actions, units, direct_fire_open)
	_fill_notes(snapshot, actor, actions, units, mode, facing_preview, sweep_targets)
	return snapshot


func _select_cell(cell: Vector2i, can_execute: bool) -> bool:
	if cell == _preview_cell and _preview_path.is_empty() and can_execute:
		return true
	clear_preview()
	_preview_cell = cell
	return false


func _discard_stale_references(actions: CombatActions) -> void:
	if _inspected_unit != null and _inspected_unit.hit_points <= 0:
		_inspected_unit = null
	if _preview_prop != null and _preview_prop not in actions.get_props():
		clear_preview()


## 방향 동작이 지금 가리키는 칸. 효시는 칸을 눌러 고정하기 전에도 마우스가 올라간 칸을 방향으로 본다(대각 이동 문서 2장).
## 가리키는 칸이 없으면 (-1, -1)이다.
func _facing_cell(actor: CombatUnit, actions: CombatActions) -> Vector2i:
	if (actor == null or not actor.is_ally
			or CombatActionRules.target_mode(_selected_action) != CombatActionRules.TargetMode.FACING):
		return Vector2i(-1, -1)
	if _preview_cell == Vector2i(-1, -1) and _selected_action == "whistle" and actions.can_whistle(actor, _hover_cell):
		return _hover_cell
	return _preview_cell


func _can_face(actor: CombatUnit, actions: CombatActions, action: String, facing: Vector2i) -> bool:
	return actions.can_sweep(actor, facing) if action == "sweep" else actions.can_whistle(actor, facing)


func _fill_highlights(snapshot: Preview, actor: CombatUnit, actions: CombatActions,
		mode: CombatActionRules.TargetMode, facing: Vector2i, combat_active: bool) -> void:
	snapshot.origin = actor.cell if actor != null else Vector2i.ZERO
	snapshot.path = _preview_path.duplicate()
	if actions.pending_kind == "reflex" and actions.pending_reactor != null:
		# 반사신경 확인 창이 열린 동안에는 회피할 후보 칸만 이동 칸처럼 보인다.
		snapshot.movement_cells.assign(actions.pending_cells)
		snapshot.origin = actions.pending_reactor.cell
		snapshot.path = []
		return
	if combat_active and not actions.is_over() and actor != null and actor.is_ally:
		if is_default_mode():
			snapshot.movement_cells.assign(actions.reachable_cells(actor).keys())
			if _hover_action != "":
				snapshot.attack_reach_cells = actions.attack_reach_cells(actor, _hover_action)
		elif _selected_action == "jump":
			snapshot.movement_cells.assign(actions.jump_cells(actor).keys())
		elif _selected_action == "moving_shot":
			snapshot.movement_cells.assign(actions.moving_shot_cells(actor))
		elif facing != Vector2i(-1, -1):
			if _selected_action == "sweep":
				snapshot.action_range_cells = actions.grid.sweep_cells(actor.cell, facing)
			else:
				snapshot.action_range_cells = actions.grid.band_cells(actor.cell, facing)
				snapshot.aim_line = facing
		elif mode == CombatActionRules.TargetMode.AIM_CELL:
			var aimed: bool = actions.can_aim(actor, _selected_action, _preview_cell)
			if aimed and _selected_action in ["keystone", "rock_wall_dismiss"]:
				snapshot.preview_prop = actions.grid.prop_at(_preview_cell)
			if aimed and _selected_action == "fissure":
				# 방향을 고르기 전에는 고를 수 있는 옆 칸을, 고른 뒤에는 낭떠러지가 될 칸을 보인다.
				if _fissure_facing == Vector2i(-1, -1):
					snapshot.action_range_cells.assign(CombatGrid.bordering_cells(_preview_cell).filter(func(next: Vector2i) -> bool:
						return actions.fissure_reason(actor, _preview_cell, next - _preview_cell).is_empty()))
				else:
					snapshot.action_range_cells.assign(actions.grounds.fissure_sites(_preview_cell, _fissure_facing - _preview_cell))
			elif aimed and _selected_action == "rock_sled":
				# 고른 아군과, 목적지를 고르기 전에는 갈 수 있는 칸을, 고른 뒤에는 옮겨 갈 길을 보인다.
				var sled_target: CombatUnit = _sled_target(actor, actions)
				snapshot.action_range_cells.assign([_preview_cell])
				snapshot.movement_cells.assign(actions.rock_sled_destinations(sled_target))
				if _sled_destination != Vector2i(-1, -1):
					snapshot.origin = _preview_cell
					snapshot.path = actions.grid.path_to(sled_target, _sled_destination)
			elif aimed and _selected_action == "rock_wall_dismiss":
				# 해제할 벽과 함께, 벽이 사라지면 열리는 이동 칸(이동 색)과 사선이 열리는 유닛 칸(도달 윤곽)을 보인다.
				var openings: Dictionary = actions.wall_openings(actions.grid.prop_at(_preview_cell))
				snapshot.action_range_cells.assign([_preview_cell])
				snapshot.movement_cells.assign(openings.paths)
				snapshot.attack_reach_cells.assign(openings.sights)
			elif aimed and _selected_action in ["trick_arrow", "keystone", "rock_wall", "stone_armor", "stone_fairy"]:
				snapshot.action_range_cells.assign([_preview_cell])
			elif aimed:
				snapshot.action_range_cells.assign(actions.aim_area(actor, _selected_action, _preview_cell))
			else:
				snapshot.action_range_cells.assign(actions.aim_cells(actor, _selected_action))
		elif mode == CombatActionRules.TargetMode.FACING:
			# 방향을 고르기 전에는 정면으로 고를 수 있는 칸을 보인다. 효시는 아무 칸이나 되므로 칸을 따로 표시하지 않는다.
			snapshot.action_range_cells = actions.facing_cells(actor, _selected_action)
		else:
			snapshot.action_range_cells = actions.action_range_cells(actor, _selected_action)
	if actor != null and actor.is_ally and not snapshot.path.is_empty():
		if _selected_action == "move":
			if not actions.move_reactors(actor, snapshot.path).is_empty():
				snapshot.warning_cells = actions.move_opportunity_cells(actor, snapshot.path)
		elif _selected_action == "jump":
			if not actions.jump_reactors(actor).is_empty():
				snapshot.warning_cells.append(actor.cell)


func _fill_cover_blocks(snapshot: Preview, actor: CombatUnit, actions: CombatActions, units: Array[CombatUnit],
		direct_fire_open: bool) -> void:
	snapshot.direct_fire = direct_fire_open and is_direct_fire_active(actor)
	if not snapshot.direct_fire:
		return
	if _selected_action == "attack":
		for prop_item: CombatGrid.Prop in actions.get_props():
			if (actions.grid.in_range(actor.cell, prop_item.cell, actor.get_attack_range())
					and actions.cover_for_prop(actor, prop_item).blocked):
				snapshot.blocked_props.append(prop_item)
	for unit: CombatUnit in units:
		if (not unit.is_ally and unit.hit_points > 0 and not unit.stealthed
				and actions.grid.in_range(actor.cell, unit.cell, actor.get_attack_range())
				and actions.cover_for_unit(actor, unit, _selected_action).blocked):
			snapshot.blocked_units.append(unit)


func _fill_notes(snapshot: Preview, actor: CombatUnit, actions: CombatActions, units: Array[CombatUnit],
		mode: CombatActionRules.TargetMode, facing_preview: bool, sweep_targets: Array[CombatUnit]) -> void:
	if _preview_target != null:
		snapshot.preview_target = _preview_target
		# 고른 동작의 명중 능력치·근접 여부를 따른다(활 후려치기는 힘 d6, 원거리 불리 없음).
		snapshot.attack_preview = actions.grid.attack_preview(actor, _preview_target, _click_action(actor))
		if _selected_action == "shove":
			snapshot.target_note = _shove_note(actor, actions, _preview_target)
		elif _selected_action == "steel_charge":
			snapshot.target_note = _steel_charge_note(actor, actions, _preview_target)
	elif _preview_prop != null:
		snapshot.preview_prop = _preview_prop
		if _selected_action == "attack" and actor != null and _preview_prop.kind == "rock":
			snapshot.rock_roll = actions.preview_rock(actor, _preview_prop)
		snapshot.target_note = _prop_note(actor, actions, _preview_prop, snapshot.rock_roll)
	elif _inspected_unit != null:
		snapshot.inspected_unit = _inspected_unit
	snapshot.show_move_mode = _selected_action == "move" or not _preview_path.is_empty()
	# 걷기·무빙샷 도약 미리보기는 안내를 숨기지만, 도착 칸이 물이면 서기 전에 물 칸 화상 규칙을, 기름 칸이면 미끌거림 안내를,
	# 걷기 경로에 기회 공격이 걸리면 사전 경고를 보인다(#503, #600, #733).
	if _selected_action != "jump" and not _preview_path.is_empty():
		var notes: Array[String] = []
		var opportunity: String = (actions.opportunity_note(actions.move_reactors(actor, _preview_path))
			if _selected_action == "move" else "")
		for note: String in [opportunity,
				actions.leave_note(actor),
				actions.water_note(_preview_cell),
				actions.slip_note(actor, _preview_path),
				actions.pickup_note(actor, _preview_path)]:
			if not note.is_empty():
				notes.append(note)
		if not notes.is_empty():
			snapshot.show_move_mode = false
			snapshot.target_note = "\n".join(notes)
	if _corner_cell != Vector2i(-1, -1):
		snapshot.show_move_mode = false
		snapshot.target_note = tr("벽 모서리가 막힘")
	elif _selected_action == "jump":
		snapshot.show_move_mode = false
		snapshot.target_note = _jump_note(actor, actions)
	elif _selected_action == "sweep" and actor != null and actor.is_ally and not actions.busy:
		snapshot.target_note = _sweep_note(actor, actions, facing_preview, sweep_targets)
	elif _selected_action == "whistle" and actor != null and actor.is_ally and not actions.busy:
		snapshot.target_note = _whistle_note(actor, facing_preview, _preview_cell != Vector2i(-1, -1), sweep_targets)
	elif _selected_action in CombatActionRules.OIL_ACTIONS and actor != null and actor.is_ally and not actions.busy:
		var oil_name: String = CombatActionRules.NAMES[_selected_action]
		snapshot.target_note = (tr("%s · 보조 행동 1 · 기름을 깔 칸을 좌클릭합니다.\n같은 칸을 다시 좌클릭하면 던집니다.") % oil_name
			if not actions.can_aim(actor, _selected_action, _preview_cell)
			else tr("%s · 보조 행동 1 · 십자 5칸 기름 3턴\n같은 칸을 다시 좌클릭하면 던집니다.") % oil_name)
	elif _selected_action in ["trick_arrow", "firework_arrow"] and actor != null and actor.is_ally and not actions.busy:
		snapshot.target_note = _arrow_note(actor, actions, units, _selected_action, _preview_cell)
	elif _selected_action == "keystone" and actor != null and actor.is_ally and not actions.busy:
		snapshot.target_note = _keystone_note(actor, actions, _preview_cell)
	elif _selected_action == "rock_wall" and actor != null and actor.is_ally and not actions.busy:
		var walls: int = actions.props.walls_of(actor).size()
		snapshot.target_note = (tr("바위벽 · 행동 1 · 세울 빈 땅을 좌클릭합니다.\n같은 칸을 다시 좌클릭하면 세웁니다.")
			if not actions.can_aim(actor, "rock_wall", _preview_cell)
			else tr("바위벽 · 행동 1 · 높이 2 · 내구도 10 · 내 벽 %d/%d%s\n같은 칸을 다시 좌클릭하면 세웁니다.") % [
				mini(walls + 1, CombatProps.MAX_WALLS), CombatProps.MAX_WALLS,
				tr(" · 가장 오래된 벽이 사라짐") if walls >= CombatProps.MAX_WALLS else ""])
	elif _selected_action == "rock_wall_dismiss" and actor != null and actor.is_ally and not actions.busy:
		snapshot.target_note = (tr("바위벽 해제 · 보조 행동 1 · 무너뜨릴 내 바위벽을 좌클릭합니다.\n같은 벽을 다시 좌클릭하면 해제합니다.")
			if not actions.can_aim(actor, "rock_wall_dismiss", _preview_cell)
			else tr("바위벽 해제 · 보조 행동 1 · 열리는 이동 칸 %d · 사선이 열리는 유닛 %d\n같은 벽을 다시 좌클릭하면 해제합니다.") % [
				snapshot.movement_cells.size(), snapshot.attack_reach_cells.size()])
	elif _selected_action == "antlion" and actor != null and actor.is_ally and not actions.busy:
		snapshot.target_note = _antlion_note(actor, actions, _preview_cell)
	elif _selected_action == "stone_armor" and actor != null and actor.is_ally and not actions.busy:
		snapshot.target_note = _stone_armor_note(actor, actions, _preview_cell)
	elif _selected_action == "fissure" and actor != null and actor.is_ally and not actions.busy:
		snapshot.target_note = _fissure_note(actor, actions, _preview_cell)
	elif _selected_action == "stone_fairy" and actor != null and actor.is_ally and not actions.busy:
		snapshot.target_note = _stone_fairy_note(actor, actions, _preview_cell)
	elif _selected_action == "rock_sled" and actor != null and actor.is_ally and not actions.busy:
		snapshot.target_note = _rock_sled_note(actor, actions)
	elif _selected_action == "vine_pull" and actor != null and actor.is_ally and not actions.busy:
		var vine_targets: Array[CombatUnit] = actions.vine_pull_targets(actor)
		snapshot.target_note = tr("덩굴 끌기 · 보조 행동 1 · 대상 %d명 · 힘 내성 DC %d\n다시 누르면 실행합니다.") % [
			vine_targets.size(), CombatActionRules.save_dc(actor, "vine_pull")]
	var hovered: Dictionary = actions.floor_loot.item_at(_hover_cell)
	if (not hovered.is_empty() and _preview_target == null and _preview_prop == null
			and _preview_path.is_empty()
			and mode not in [CombatActionRules.TargetMode.AIM_CELL, CombatActionRules.TargetMode.FACING]
			and _selected_action not in ["jump", "moving_shot"]):
		snapshot.show_move_mode = false
		snapshot.target_note = tr("바닥 아이템 · %s") % (actions.loot.describe(hovered) if actions.loot != null else "")


func _shove_note(actor: CombatUnit, actions: CombatActions, target: CombatUnit) -> String:
	if not actions.can_target(actor, target, "shove"):
		return (tr("벽 모서리가 막힘") if _shove_corner_blocked(actor, actions, target) else tr("밀치기를 사용할 수 없음"))
	var cell: Vector2i = actions.grid.push_destination(actor.cell, target.cell)
	var landing: String = actions.shove_landing(target, cell)
	var chance: float = 1.0
	if CombatActionRules.shove_saves(actor, target):
		chance -= CombatActionRules.save_chance(actor, target, "shove")
	return (tr("밀려날 칸: %d, %d") % [cell.x, cell.y]
		+ ("" if landing.is_empty() else " · " + landing) + " · " + tr("밀칠 확률 %.1f%%") % (chance * 100.0))


## 주변의 대상이나 대상이 밀려날 칸 사이의 벽 모서리가 막혔는지.
func _shove_corner_blocked(actor: CombatUnit, actions: CombatActions, target: CombatUnit) -> bool:
	return (actor != null and CombatGrid.distance(actor.cell, target.cell) == 1
		and (actions.grid.is_corner_blocked(actor.cell, target.cell)
			or actions.grid.is_corner_blocked(target.cell, CombatGrid.push_destination(actor.cell, target.cell))))


func _steel_charge_note(actor: CombatUnit, actions: CombatActions, target: CombatUnit) -> String:
	if not actions.can_target(actor, target, "steel_charge"):
		return (tr("벽 모서리가 막힘") if actions.grid.is_corner_blocked(actor.cell, target.cell)
			else tr("강철 돌진을 사용할 수 없음"))
	# 전진하는 아군은 대상이 있던 칸에 도착해 그 칸의 아이템을 줍는다 (환경요소 3-5).
	var advance: String = actions.pickup_note(actor, [target.cell])
	if actions.grid.can_shove(actor, target):
		var cell: Vector2i = actions.grid.push_destination(actor.cell, target.cell)
		var landing: String = actions.shove_landing(target, cell)
		return (tr("명중하면 밀려날 칸: %d, %d") % [cell.x, cell.y] + ("" if landing.is_empty() else " · " + landing)
			+ ("" if advance.is_empty() else " · " + advance))
	return (tr("밀려날 칸이 막힘 · 명중하면 피해만, 쓰러뜨리면 그 칸으로 전진")
		+ ("" if advance.is_empty() else " · " + advance))


func _prop_note(actor: CombatUnit, actions: CombatActions, prop: CombatGrid.Prop,
		roll: CombatProps.RockRoll) -> String:
	var note: String = tr("기본 공격만 가능")
	var title: String = tr("바위") if prop.kind == "rock" else (tr("바위벽 · 내구도 %d/10") % prop.hit_points
		if prop.kind == "rock_wall" else tr("나무 상자 · 내구도 %d/6") % prop.hit_points)
	if _selected_action == "attack" and actor != null:
		var action: String = CombatActionRules.basic_attack(actor)
		if prop.kind == "rock":
			var direction: String = {
				Vector2i.RIGHT: tr("오른쪽 아래"), Vector2i.DOWN: tr("왼쪽 아래"),
				Vector2i.LEFT: tr("왼쪽 위"), Vector2i.UP: tr("오른쪽 위")
			}.get(roll.direction, tr("방향 없음"))
			var collisions: Array[String] = []
			for unit: CombatUnit in roll.collisions:
				var landing: String = actions.rock_collision_note(roll, unit)
				collisions.append((tr("아군 피해 4: %s") if unit.is_ally else tr("적 피해 4: %s")) % unit.get_display_name()
					+ ("" if landing.is_empty() else " · " + landing))
			note = tr("행동 1 · 피해 굴림 없음\n%s · %d칸 · %s\n%s\n같은 바위를 다시 좌클릭하면 굴립니다.") % [
				direction, roll.cells.size(), roll.reason,
				", ".join(collisions) if not collisions.is_empty() else tr("충돌 없음")]
		else:
			var ability: CombatUnit.Ability = CombatActionRules.damage_ability(actor, action)
			var modifier: int = actor.get_ability_modifier(ability)
			var minimum: int = CombatActionRules.prop_damage(actor, action, maxi(1, 1 + modifier))
			var maximum: int = CombatActionRules.prop_damage(actor, action, maxi(1, actor.get_ability_sides(ability) + modifier))
			note = (tr("피해 %d~%d · 행동 1 · 자동 명중\n같은 바위벽을 다시 좌클릭하면 공격합니다.") if prop.kind == "rock_wall"
				else tr("피해 %d~%d · 행동 1 · 자동 명중\n같은 상자를 다시 좌클릭하면 공격합니다.")) % [minimum, maximum]
		if not actions.can_attack_prop(actor, prop, action):
			if actor.action_left <= 0:
				note = tr("행동 없음")
			elif actor.is_stunned:
				note = tr("기절하여 공격 불가")
			else:
				note = actions.unavailable_reason(actor, action)
				if note.is_empty():
					note = (tr("벽 모서리가 막힘") if actions.grid.is_corner_blocked(actor.cell, prop.cell)
						else tr("사거리 또는 높이 조건을 확인"))
	return title + "\n" + note


func _jump_note(actor: CombatUnit, actions: CombatActions) -> String:
	var note: String = tr("점프 · 착지할 칸을 우클릭합니다.\n같은 칸을 다시 우클릭하면 확정합니다.")
	if _preview_path.is_empty():
		return note
	var cell: Vector2i = _preview_cell
	var jump_oa: Array[CombatUnit] = actions.jump_reactors(actor)
	var fall: int = actions.fall_damage(actor, cell)
	note = tr("점프 · 이동 %d · 보조 행동 1\n%s · %s") % [actions.jump_cells(actor).get(cell, 0),
		actions.opportunity_note(jump_oa) if not jump_oa.is_empty() else tr("기회 공격 없음"),
		tr("낙하 피해 %d") % fall if fall > 0 else tr("낙하 없음")]
	var leaving: String = actions.leave_note(actor)
	if not leaving.is_empty():
		note += "\n" + leaving
	var water: String = actions.water_note(cell)
	if not water.is_empty():
		note += "\n" + water
	# 점프는 넘어가는 중간 칸에 서지 않으므로 미끌거림은 착지 칸 기준이다(#600).
	var slip: String = actions.slip_note(actor, [cell])
	if not slip.is_empty():
		note += "\n" + slip
	var pickup: String = actions.pickup_note(actor, [cell])
	if not pickup.is_empty():
		note += "\n" + pickup
	return note


func _sweep_note(actor: CombatUnit, actions: CombatActions, facing_preview: bool,
		sweep_targets: Array[CombatUnit]) -> String:
	if not facing_preview:
		return tr("휩쓸기 · 정면으로 삼을 주변 칸을 좌클릭합니다.\n같은 칸을 다시 좌클릭하면 실행합니다.")
	if sweep_targets.is_empty():
		return tr("휩쓸기 · 행동 1 · 영향 칸에 적이 없음\n같은 칸을 다시 좌클릭하면 실행합니다.")
	var chances: Array[String] = []
	for target: CombatUnit in sweep_targets:
		chances.append("%s %.1f%%" % [target.get_display_name(), actions.sweep_chance(actor, target) * 100.0])
	return tr("휩쓸기 · 행동 1 · 시계방향 명중률\n%s\n같은 칸을 다시 좌클릭하면 실행합니다.") % " → ".join(chances)


## 효시는 누른 칸이 목표가 아니라 방향만 정하므로, 방향을 고정하기 전에는 그 사실과 띠에 걸리는 적 수를 보인다(대각 이동 문서 2장).
func _whistle_note(actor: CombatUnit, facing_preview: bool, locked: bool, sweep_targets: Array[CombatUnit]) -> String:
	if not facing_preview:
		return tr("효시 · 겨눌 쪽의 칸을 좌클릭합니다. 누른 칸은 방향만 정합니다.\n같은 칸을 다시 좌클릭하면 실행합니다.")
	if not locked:
		return tr("효시 · 행동 1 · 띠 안의 적 %d명\n좌클릭하면 방향을 고정합니다. 누른 칸은 방향만 정합니다.") % sweep_targets.size()
	if sweep_targets.is_empty():
		return tr("효시 · 행동 1 · 영향 칸에 적이 없음\n같은 칸을 다시 좌클릭하면 실행합니다.")
	var chances: Array[String] = []
	for target: CombatUnit in sweep_targets:
		chances.append(CombatActionRules.save_chance_text(actor, target, "whistle"))
	return tr("효시 · 행동 1 · 전투마다 1 · 의지 내성 성공률\n%s\n같은 칸을 다시 좌클릭하면 실행합니다.") % " · ".join(chances)


## 쐐기돌은 칸을 겨누지만 기본 공격이라 확정 전에 명중률과 유리·불리 요인을 보인다(전투 기획서 4-2).
func _keystone_note(actor: CombatUnit, actions: CombatActions, cell: Vector2i) -> String:
	var action_name: String = CombatActionRules.NAMES["keystone"]
	if not actions.can_aim(actor, "keystone", cell):
		return tr("%s · 행동 1 · 적이나 오브젝트가 있는 칸을 좌클릭합니다.\n같은 칸을 다시 좌클릭하면 던집니다.") % action_name
	var target: Object = actions.keystone_target(actor, cell)
	if target is CombatUnit:
		var preview: CombatChecks.AttackPreview = actions.grid.attack_preview(actor, target as CombatUnit, "keystone")
		return tr("%s · 행동 1 · %s 명중률 %.1f%% · %s\n같은 칸을 다시 좌클릭하면 던집니다.") % [action_name,
			(target as CombatUnit).get_display_name(), preview.chance * 100.0,
			CombatActionRules.roll_mode_text(preview.mode, preview.factors)]
	return tr("%s · 행동 1 · 오브젝트는 명중굴림 없음\n같은 칸을 다시 좌클릭하면 던집니다.") % action_name


## 개미지옥 안내. 사거리 안인데 고를 수 없는 칸은 그 이유(시전자 칸 포함 등)를 보인다(마법사 문서).
func _antlion_note(actor: CombatUnit, actions: CombatActions, cell: Vector2i) -> String:
	var action_name: String = CombatActionRules.NAMES["antlion"]
	var reason: String = actions.antlion_reason(actor, cell)
	if not reason.is_empty():
		var usage: String = tr("%s · 행동 1 · 마법 슬롯 1 · 가운데 칸을 좌클릭합니다.\n같은 칸을 다시 좌클릭하면 펼칩니다.") % action_name
		# 사거리 밖(칸을 고르기 전 포함)은 사용법만, 사거리 안인데 막힌 칸은 이유를 덧붙인다.
		return usage if reason == actions.out_of_range_text(actor, "antlion") else usage + "\n" + reason
	var caught: Array[String] = []
	for cell_in_area: Vector2i in actions.aim_area(actor, "antlion", cell):
		var unit: CombatUnit = actions.grid.unit_at(cell_in_area)
		if unit != null:
			caught.append(unit.get_display_name() + (" (%s)" % tr("아군") if unit.is_ally else ""))
	return tr("%s · 행동 1 · 마법 슬롯 1 · %d칸 · 집중 최대 %d턴\n걸리는 유닛: %s\n같은 칸을 다시 좌클릭하면 펼칩니다.") % [action_name,
		actions.aim_area(actor, "antlion", cell).size(), CombatActionRules.CONCENTRATION_TURNS,
		", ".join(caught) if not caught.is_empty() else tr("없음")]


## 돌갑옷 안내. 사거리 안의 아군인데 고를 수 없으면 그 이유(이미 걸림, 높이 차)를 보인다.
func _stone_armor_note(actor: CombatUnit, actions: CombatActions, cell: Vector2i) -> String:
	var usage: String = tr("돌갑옷 · 보조 행동 1 · 아군(본인 포함)을 좌클릭합니다.\n같은 칸을 다시 좌클릭하면 겁니다.")
	var reason: String = actions.stone_armor_reason(actor, cell)
	if not reason.is_empty():
		return usage if reason == tr("사거리 0~%d칸 안의 아군이 아님") % CombatActionRules.aim_range(actor, "stone_armor") else usage + "\n" + reason
	var target: CombatUnit = actions.grid.unit_at(cell)
	return tr("돌갑옷 · 보조 행동 1 · %s AC %d → %d · 이동하면 사라짐\n같은 칸을 다시 좌클릭하면 겁니다.") % [
		target.get_display_name(), actions.grid.armor_class(target),
		actions.grid.armor_class(target) + CombatActionRules.STONE_ARMOR_BONUS]


## 돌멩이 요정 안내. 고를 수 없는 칸이면 그 이유(높이 차, 빈 땅 아님)를 보인다.
func _stone_fairy_note(actor: CombatUnit, actions: CombatActions, cell: Vector2i) -> String:
	var usage: String = tr("돌멩이 요정 · 보조 행동 1 · 전투마다 1회 · 사거리 %d~%d의 빈 땅을 좌클릭합니다.\n같은 칸을 다시 좌클릭하면 부릅니다.") % [
		CombatActionRules.aim_min_range("stone_fairy"), CombatActionRules.aim_range(actor, "stone_fairy")]
	if cell == Vector2i(-1, -1):
		return usage
	var reason: String = actions.stone_fairy_reason(actor, cell)
	return usage if reason.is_empty() else usage + "\n" + reason


## 바위 썰매 안내. 대상과 목적지를 고르는 순서를 보이고, 목적지를 고르면 옮겨 가는 걸음 수를 보인다(마법사 문서).
func _rock_sled_note(actor: CombatUnit, actions: CombatActions) -> String:
	var action_name: String = CombatActionRules.NAMES["rock_sled"]
	var target: CombatUnit = _sled_target(actor, actions)
	if target == null:
		return tr("%s · 행동 1 · 마법 슬롯 1 · 옮길 아군(본인 포함)을 좌클릭합니다.\n갈 수 있는 칸이 없는 아군은 고를 수 없습니다.") % action_name
	if _sled_destination == Vector2i(-1, -1):
		return tr("%s · 행동 1 · 마법 슬롯 1 · 대상: %s · %d칸 이내의 칸을 좌클릭합니다.\n기회 공격·장판 이탈 판정 없음 · 대상 이동력 소모 없음") % [
			action_name, target.get_display_name(), CombatActionRules.ROCK_SLED_DISTANCE]
	return tr("%s · 행동 1 · 마법 슬롯 1 · %s %d칸 이동\n같은 칸을 다시 좌클릭하면 옮깁니다.") % [action_name, target.get_display_name(),
		actions.grid.path_to(target, _sled_destination).size()]


## 갈라진 대지 안내. 가운데 칸과 방향 칸을 고르는 순서를 보이고, 고를 수 없으면 그 이유를 보인다(마법사 문서).
func _fissure_note(actor: CombatUnit, actions: CombatActions, cell: Vector2i) -> String:
	var action_name: String = CombatActionRules.NAMES["fissure"]
	var usage: String = tr("%s · 행동 1 · 마법 슬롯 1 · 가운데 칸을 좌클릭한 뒤 옆 칸을 눌러 방향을 정합니다.\n같은 옆 칸을 다시 좌클릭하면 가릅니다.") % action_name
	var reason: String = actions.fissure_reason(actor, cell)
	if not reason.is_empty():
		# 사거리 밖(칸을 고르기 전 포함)은 사용법만, 사거리 안인데 막힌 칸은 이유를 덧붙인다.
		return usage if reason == actions.out_of_range_text(actor, "fissure") else usage + "\n" + reason
	if _fissure_facing == Vector2i(-1, -1):
		return usage
	var direction: Vector2i = _fissure_facing - cell
	reason = actions.fissure_reason(actor, cell, direction)
	if not reason.is_empty():
		return usage + "\n" + reason
	var pushed: Array[String] = []
	for site: Vector2i in actions.grounds.fissure_sites(cell, direction):
		var unit: CombatUnit = actions.grid.unit_at(site)
		if unit != null:
			pushed.append(unit.get_display_name() + (" (%s)" % tr("아군") if unit.is_ally else ""))
	return tr("%s · 행동 1 · 마법 슬롯 1 · 낭떠러지 %d칸 · 집중 최대 %d턴\n밀려나는 유닛: %s\n같은 옆 칸을 다시 좌클릭하면 가릅니다.") % [
		action_name, actions.grounds.fissure_sites(cell, direction).size(), CombatActionRules.CONCENTRATION_TURNS,
		", ".join(pushed) if not pushed.is_empty() else tr("없음")]


## 두 화살의 안내 문구. 칸을 고르기 전에는 사용법을, 고른 뒤에는 확률과 맞는 유닛을 보인다.
func _arrow_note(actor: CombatUnit, actions: CombatActions, units: Array[CombatUnit],
		action: String, cell: Vector2i) -> String:
	var action_name: String = CombatActionRules.NAMES[action]
	if not actions.can_aim(actor, action, cell):
		return tr("%s · 행동 1 · 겨눌 칸을 좌클릭합니다.\n같은 칸을 다시 좌클릭하면 쏩니다.") % action_name
	if action == "trick_arrow":
		var note: String = tr("장난스러운 화살 · 행동 1 · 삐끗 16.7% · 물 33.3% · 화염 50%")
		var target: CombatUnit = actions.grid.unit_at(cell)
		if target != null and target.hit_points > 0:
			var preview: CombatChecks.AttackPreview = actions.grid.attack_preview(actor, target, action)
			note += "\n" + tr("%s 명중률 %.1f%%") % [target.get_display_name(), preview.chance * 100.0]
			if target.is_ally:
				note += " · " + tr("아군")
		if actions.grid.is_tree(cell):
			note += "\n" + tr("화염이 나오면 나무가 타서 길이 열림")
		return note + "\n" + tr("같은 칸을 다시 좌클릭하면 쏩니다.")
	var chances: Array[String] = []
	for unit: CombatUnit in units:
		if unit.hit_points > 0 and unit.cell in actions.aim_area(actor, action, cell):
			chances.append("%s %.1f%%" % [unit.get_display_name(), CombatActionRules.save_chance(actor, unit, action) * 100.0])
	var firework: String = tr("폭죽 화살 · 행동 1 · 막당 1 · 아군과 자신도 맞음\n민첩 내성 성공률: %s\n같은 칸을 다시 좌클릭하면 쏩니다.") % (
		" · ".join(chances) if not chances.is_empty() else tr("대상 없음"))
	if actions.aim_area(actor, action, cell).any(func(area_cell: Vector2i) -> bool: return actions.grid.is_tree(area_cell)):
		firework += "\n" + tr("나무가 타서 길이 열림")
	return firework
