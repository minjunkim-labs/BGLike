class_name CombatSelection
extends RefCounted
## 전투 조작의 선택·취소·확정과 미리보기 스냅샷·호버 엄폐 계산.
## 화면 좌표 변환과 비동기 실행·표시는 battle이 맡는다.

## 2클릭 또는 재선택, 혹은 즉시 실행으로 확정된 실행 명령.
const Command = CombatActions.Command


## 쏘거나 던지는 동작이 겨눈 곳과 엄폐 판정 결과.
class CoverHover extends RefCounted:
	var active: bool = false
	var origin: Vector2i = Vector2i(-1, -1)
	var target_cell: Vector2i = Vector2i(-1, -1)
	var result: CombatCover.Result
	## 겨눈 칸에 선 적. 빈 칸이나 사물이면 null이다.
	var unit: CombatUnit
	## 엄폐 위로 넘겨 쏘는 곡사인지.
	var lob: bool = false


## 이동 칸 하나(stand)에 섰을 때 action으로 닿는 칸과 맞힐 수 있는 적. 볼 칸이 없으면 stand가 (-1, -1)이다.
class StandReach extends RefCounted:
	var stand: Vector2i = Vector2i(-1, -1)
	var action: String = ""
	var cells: Array[Vector2i] = []
	var targets: Array[CombatUnit] = []

	func target_cells() -> Array[Vector2i]:
		var result: Array[Vector2i] = []
		result.assign(targets.map(func(unit: CombatUnit) -> Vector2i: return unit.cell))
		return result


## 현재 선택 상태와 전투 상태를 바탕으로 계산한 UI·맵 표시용 스냅샷.
class Preview extends RefCounted:
	var selected_action: String = "attack"
	var action_explicit: bool = false
	var movement_cells: Array[Vector2i] = []
	var attack_reach_cells: Array[Vector2i] = []
	var action_range_cells: Array[Vector2i] = []
	var stand_reach: StandReach = StandReach.new()
	var path: Array[Vector2i] = []
	var warning_cells: Array[Vector2i] = []
	var origin: Vector2i = Vector2i.ZERO
	var previewed_units: Array[CombatUnit] = []
	var direct_fire: bool = false
	var blocked_props: Array[CombatGrid.Prop] = []
	var blocked_units: Array[CombatUnit] = []
	var preview_target: CombatUnit
	var attack_preview: CombatChecks.AttackPreview
	## 안내(note)가 따로 있는 동작이 겨눈 유닛마다의 명중률. 맵의 그 유닛 옆에 붙는다.
	var chances: Dictionary[CombatUnit, CombatChecks.AttackPreview] = {}
	## 지각 해일이 유닛마다 미는 길. 맵이 도착 칸과 부딪힘을 그린다.
	var wave_pushes: Array[CombatActions.WavePush] = []
	## 지각 해일로 부딪히는 유닛의 기절 확률. 그 유닛 위에 기절 그림과 함께 붙는다.
	var stun_chances: Dictionary[CombatUnit, float] = {}
	## 겨눈 유닛 위에 붙는 한마디(낙사, 낙하 피해, 밀리지 않음).
	var unit_notes: Dictionary[CombatUnit, String] = {}
	## 겨눈 물체. 금색 윤곽을 두르고 상자·바위벽이면 남은 내구도를 적는다. 쐐기돌이나 바위벽 해제처럼 칸을 겨누는 동작은 그 칸의 물체다.
	var preview_prop: CombatGrid.Prop
	var rock_roll: CombatProps.RockRoll
	var inspected_unit: CombatUnit
	var show_move_mode: bool = false
	var note: CombatActionNote = CombatActionNote.new()
	## note의 평문. 글을 넣으면 이름과 누를 것이 없는 안내가 된다.
	var target_note: String:
		get:
			return note.text()
		set(value):
			note = CombatActionNote.plain(value)


var _selected_action: String = "attack"
## 스킬 바에서 동작(기본 공격 포함)을 명시적으로 골랐는지(#761).
## 거짓이면 기본 조작 상태(이동 가능 파랑만)를 보인다.
var _action_explicit: bool = false
## 스킬 바에서 마우스를 올린 동작. 기본 상태에서 이 동작의 도달 윤곽을 미리 보인다(#976).
var _hover_action: String = ""
## 집중 칸에서 마우스를 올린 집중. 그 장판의 칸을 맵에 짚어 보인다.
var _hover_concentration: String = ""
var _preview_target: CombatUnit
var _preview_prop: CombatGrid.Prop
var _preview_cell: Vector2i = Vector2i(-1, -1)
var _preview_path: Array[Vector2i] = []
## 바위 썰매에서 고른 아군 칸(_preview_cell)을 옮길 목적지 칸. 고르기 전에는 (-1, -1)이다.
var _sled_destination: Vector2i = Vector2i(-1, -1)
var _inspected_unit: CombatUnit
var _hover_cell: Vector2i = Vector2i(-1, -1)
## 고른 칸으로 갈 수 없는 까닭(집중, 벽 모서리). 그런 칸을 누르지 않았으면 비어 있다.
var _blocked_reason: String = ""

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
var hover_cell: Vector2i:
	get:
		return _hover_cell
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
	_sled_destination = Vector2i(-1, -1)
	_blocked_reason = ""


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


## 집중 칸 호버를 갱신한다. 바뀌었으면 참을 돌려준다.
func set_hover_concentration(skill: String) -> bool:
	if skill == _hover_concentration:
		return false
	_hover_concentration = skill
	return true


## 스킬 바 호버 동작을 갱신한다. 바뀌었으면 참을 돌려준다. 빈 문자열은 호버가 끝났다는 뜻이다(#976).
func set_hover_action(action: String) -> bool:
	if action == _hover_action:
		return false
	_hover_action = action
	return true


## 고른 도착 칸이 있으면 그 칸에서, 없으면 마우스가 가리키는 이동 칸에서 닿는 곳. 기본 공격으로 재고,
## 도착 칸을 고른 채 스킬 칸에 마우스를 올린 동안에는 그 스킬로 잰다.
func stand_reach(actor: CombatUnit, actions: CombatActions, units: Array[CombatUnit]) -> StandReach:
	var reach: StandReach = StandReach.new()
	if (actor == null or not actor.is_ally or actions.busy or actions.is_over() or not actions.pending_kind.is_empty()
			or not (is_default_mode() or CombatActionRules.target_mode(_selected_action) == CombatActionRules.TargetMode.MOVE)
			or _preview_target != null or _preview_prop != null):
		return reach
	var landings: Dictionary[Vector2i, int] = _landing_costs(actor, actions)
	if not _preview_path.is_empty():
		reach.stand = _preview_cell
	elif _hover_action.is_empty() and _hover_cell != actor.cell and landings.has(_hover_cell):
		reach.stand = _hover_cell
	else:
		return reach
	reach.action = _hover_action if not _hover_action.is_empty() else CombatActionRules.basic_attack(actor)
	reach.cells = actions.reach_from(actor, reach.action, reach.stand, landings.get(reach.stand, 0), _selected_action)
	if not reach.cells.is_empty():
		for unit: CombatUnit in units:
			if not unit.is_ally and unit.hit_points > 0 and _can_hit_unit(actor, actions, unit, reach.action, reach.stand):
				reach.targets.append(unit)
	return reach


## 지금 고르는 이동 동작으로 갈 수 있는 칸과 거기까지 드는 이동력.
func _landing_costs(actor: CombatUnit, actions: CombatActions) -> Dictionary[Vector2i, int]:
	if _selected_action == "jump":
		return actions.jump_cells(actor)
	if _selected_action != "moving_shot":
		return actions.reachable_cells(actor)
	var costs: Dictionary[Vector2i, int] = {}
	for cell: Vector2i in actions.moving_shot_cells(actor):
		costs[cell] = 0
	return costs


## 바닥 호버 칸을 갱신한다. 바닥 아이템 표시나 효시·지각 해일의 겨눈 방향이 바뀔 때만 true를 돌려준다.
func set_hover_cell(cell: Vector2i, actions: CombatActions) -> bool:
	if cell == _hover_cell:
		return false
	var affected: bool = (not actions.floor_loot.item_at(_hover_cell).is_empty()
		or not actions.floor_loot.item_at(cell).is_empty()
		or (_selected_action in CombatActionRules.FREE_FACING_ACTIONS and _preview_cell == Vector2i(-1, -1)))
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


## 집중 칸의 단추로 집중을 끝내거나(END) 1턴 늘린다(EXTEND).
func concentration_command(kind: Command.Kind, skill: String) -> Command:
	clear_preview()
	var command: Command = Command.new()
	command.kind = kind
	command.action = skill
	return command


## 우클릭으로 이동 목적지를 고른다. 유효한 같은 칸을 다시 누르면 실행 명령을 돌려준다. 고르던 동작은 그만두고 걷는다.
func choose_move(actor: CombatUnit, actions: CombatActions, cell: Vector2i) -> Command:
	var path: Array[Vector2i] = []
	if actor != null and actor.is_ally and actions.can_move(actor, cell):
		path = actions.grid.path_to(actor, cell)
	var walking: bool = _selected_action == "move"
	_selected_action = "move"
	_action_explicit = false
	if walking and _confirms_path(path, cell):
		return _path_command(Command.Kind.MOVE, cell)
	_preview_landing(actor, actions, path, cell)
	return Command.new()


## 좌클릭한 칸을 착지 칸 고르기로 받는지. 점프는 다른 스킬처럼 뛸 수 없는 칸을 눌러도 고른 채로 둔다.
## 무빙샷은 공격 뒤에 저절로 골라지므로, 도약할 수 없는 칸을 누르면 그만두고 보통 클릭으로 본다.
## 벽 모서리에 막힌 빈 칸만은 고른 채로 두고 까닭을 알린다. 유닛이나 오브젝트가 있으면 그것을 고르는 클릭이다.
func takes_landing(actor: CombatUnit, actions: CombatActions, cell: Vector2i) -> bool:
	if _selected_action != "moving_shot":
		return _selected_action == "jump"
	return cell in actions.moving_shot_cells(actor) or (actions.grid.is_corner_blocked(actor.cell, cell)
		and actions.grid.unit_at(cell) == null and actions.grid.prop_at(cell) == null)


## 좌클릭으로 점프·무빙샷의 착지 칸을 고른다. 유효한 같은 칸을 다시 누르면 실행 명령을 돌려준다.
func choose_landing(actor: CombatUnit, actions: CombatActions, cell: Vector2i) -> Command:
	_inspected_unit = null
	var path: Array[Vector2i] = []
	if _selected_action == "moving_shot":
		if cell in actions.moving_shot_cells(actor):
			path = [cell]
	elif actions.jump_cells(actor).has(cell):
		path = actions.grid.jump_path(actor, cell)
	if _confirms_path(path, cell):
		return _path_command(Command.Kind.MOVING_SHOT if _selected_action == "moving_shot" else Command.Kind.JUMP, cell)
	_preview_landing(actor, actions, path, cell)
	return Command.new()


func _confirms_path(path: Array[Vector2i], cell: Vector2i) -> bool:
	return not path.is_empty() and not _preview_path.is_empty() and cell == _preview_cell


func _path_command(kind: Command.Kind, cell: Vector2i) -> Command:
	clear_preview()
	var command: Command = Command.new()
	command.kind = kind
	command.action = _selected_action
	command.cell = cell
	return command


func _preview_landing(actor: CombatUnit, actions: CombatActions, path: Array[Vector2i], cell: Vector2i) -> void:
	clear_preview()
	if not path.is_empty():
		_preview_cell = cell
		_preview_path = path.duplicate()
	elif actor == null or not actor.is_ally or cell == actor.cell:
		return
	elif not actor.concentrations().is_empty():
		_blocked_reason = tr("집중 중에는 이동할 수 없음")
	elif actions.grid.is_corner_blocked(actor.cell, cell):
		_blocked_reason = tr("벽 모서리가 막힘")


## 지금 선택으로 대상을 눌렀을 때 쓰는 동작. 공용 `attack`은 직업의 기본 공격(마법사는 쐐기돌)으로 바꾼다(#1002).
func _click_action(actor: CombatUnit) -> String:
	return CombatActionRules.basic_attack(actor) if _selected_action == "attack" else _selected_action


## from_cell(기본은 지금 칸)에서 action으로 unit을 칠 수 있는지. 쐐기돌처럼 칸을 겨누는 기본 공격은 유닛이 선 칸을 본다(#1002).
func _can_hit_unit(actor: CombatUnit, actions: CombatActions, unit: CombatUnit, action: String,
		from_cell: Vector2i = Vector2i(-1, -1)) -> bool:
	if CombatActionRules.target_mode(action) == CombatActionRules.TargetMode.AIM_CELL:
		return CombatActionRules.is_ready(actor, action) and actions.can_aim(actor, action, unit.cell, from_cell)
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
	if action == "rock_sled":
		return _choose_rock_sled(actor, actions, cell)
	if _select_cell(cell, actions.can_aim(actor, action, cell)):
		clear_preview()
		return _aim_command(action, cell)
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


## 방향 동작. 휩쓸기는 주변 8칸 중 하나를, 효시와 지각 해일은 자기 칸이 아닌 맵 안 아무 칸을 누르고, 같은 칸(지각 해일은 같은 방향)을 다시 누르면 실행 명령을 돌려준다.
func choose_facing(actor: CombatUnit, actions: CombatActions, facing: Vector2i) -> Command:
	var action: String = _selected_action
	if (actor == null or facing == actor.cell or not actions.grid.is_inside(facing)
			or (action == "sweep" and CombatGrid.distance(actor.cell, facing) != 1)):
		clear_preview()
		return Command.new()
	if action == "crust_wave":
		# 방향만 고르므로 같은 쪽의 다른 칸을 눌러도 같은 선택이다.
		facing = actor.cell + CombatGrid.straight_direction(actor.cell, facing)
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


## 현재 선택이 엄폐에 막히는 아군의 동작인지 돌려준다.
func is_direct_fire_active(actor: CombatUnit) -> bool:
	return (actor != null and actor.is_ally and CombatCover.is_direct_fire(actor, _selected_action))


## 지금 선택으로 쏘거나 던질 동작. 투사체가 없거나 지금 쓸 수 없는 동작이면 빈 문자열이다.
func shot_action(actor: CombatUnit, actions: CombatActions) -> String:
	if actor == null or not actor.is_ally or not actions.status_clock.can_act(actor):
		return ""
	var action: String = _click_action(actor)
	if not CombatCover.is_direct_fire(actor, action) and not CombatCover.is_lobbed(actor, action):
		return ""
	return action if CombatActionRules.is_ready(actor, action) else ""


## 쏘거나 던지는 동작 중 마우스가 올라간 적 유닛이나 환경 오브젝트를 겨눈 결과를 돌려준다.
## 칸을 겨누는 동작은 누르면 골라질 hovered_cell을 본다. 효시는 띠가 이미 보이므로 그 안의 가려진 적만 알린다.
func evaluate_cover_hover(actor: CombatUnit, actions: CombatActions, units: Array[CombatUnit],
		hovered_unit: CombatUnit, hovered_prop: CombatGrid.Prop, hovered_cell: Vector2i = Vector2i(-1, -1)) -> CoverHover:
	var hover: CoverHover = CoverHover.new()
	var action: String = shot_action(actor, actions)
	if action.is_empty():
		if not is_direct_fire_active(actor):
			return hover
		# 행동을 썼거나 넘어져 쏘지 못해도 가려진 적은 회색이므로 막힌 까닭은 알린다.
		hover = _aim_at(actor, actions, units, _selected_action, hovered_unit, hovered_prop, hovered_cell)
		return hover if hover.active and hover.result.blocked else CoverHover.new()
	return _aim_at(actor, actions, units, action, hovered_unit, hovered_prop, hovered_cell)


func _aim_at(actor: CombatUnit, actions: CombatActions, units: Array[CombatUnit], action: String,
		hovered_unit: CombatUnit, hovered_prop: CombatGrid.Prop, hovered_cell: Vector2i) -> CoverHover:
	var hover: CoverHover = CoverHover.new()
	hover.origin = actor.cell
	hover.lob = CombatCover.is_lobbed(actor, action)
	match CombatActionRules.target_mode(_selected_action):
		CombatActionRules.TargetMode.AIM_CELL:
			if hovered_cell != actor.cell and hovered_cell in actions.open_aim_cells(actor, action):
				var occupant: CombatUnit = actions.grid.unit_at(hovered_cell)
				hover.active = true
				hover.target_cell = hovered_cell
				hover.unit = occupant if occupant != null and not occupant.is_ally and not occupant.stealthed else null
				hover.result = actions.cover_for_cell(actor, hovered_cell, action)
			return hover
		CombatActionRules.TargetMode.FACING:
			if _selected_action == "whistle" and hovered_unit != null and hovered_unit in actions.whistle_band_enemies(actor, _facing_cell(actor, actions)):
				hover.target_cell = hovered_unit.cell
				hover.unit = hovered_unit
				hover.result = actions.cover_for_unit(actor, hovered_unit, action)
				hover.active = hover.result.blocked
			return hover
	if (hovered_unit != null and hovered_unit in units and hovered_unit.hit_points > 0
			and not hovered_unit.is_ally and not hovered_unit.stealthed
			and (_can_hit_unit(actor, actions, hovered_unit, action) if hover.lob
				else actions.grid.in_range(actor.cell, hovered_unit.cell, actor.get_attack_range()))):
		hover.active = true
		hover.target_cell = hovered_unit.cell
		hover.unit = hovered_unit
		hover.result = actions.cover_for_unit(actor, hovered_unit, action)
		return hover
	if (_selected_action == "attack" and hovered_prop != null and hovered_prop in actions.grid.props and hovered_prop.hit_points > 0
			and (actions.can_attack_prop(actor, hovered_prop, action) if hover.lob
				else actions.grid.in_range(actor.cell, hovered_prop.cell, actor.get_attack_range()))):
		hover.active = true
		hover.target_cell = hovered_prop.cell
		hover.result = actions.cover_for_prop(actor, hovered_prop, action)
	return hover


## 한 번 눌러 고른 적·사물·칸을 겨눈 결과. 마우스가 다른 곳에 있어도 무엇을 골랐는지 보이게 한다.
func evaluate_chosen_shot(actor: CombatUnit, actions: CombatActions, units: Array[CombatUnit]) -> CoverHover:
	if CombatActionRules.target_mode(_selected_action) == CombatActionRules.TargetMode.FACING:
		return CoverHover.new()
	return evaluate_cover_hover(actor, actions, units, _preview_target, _preview_prop, _preview_cell)


## 한 번 눌러 고른 유닛. 지금 고른 동작으로 칠 수 없으면 null이다.
func chosen_unit(actor: CombatUnit, actions: CombatActions) -> CombatUnit:
	if actor == null or _preview_target == null or not _can_hit_unit(actor, actions, _preview_target, _click_action(actor)):
		return null
	return _preview_target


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
		match _selected_action:
			"sweep":
				sweep_targets = actions.sweep_targets(actor, facing)
			"crust_wave":
				sweep_targets = actions.crust_wave_targets(actor, facing)
				snapshot.wave_pushes = actions.crust_wave_pushes(actor, facing)
			_:
				sweep_targets = actions.whistle_targets(actor, facing)
	var area_targets: Array[CombatUnit] = []
	if _selected_action == "vine_pull" and actor != null and actor.is_ally:
		area_targets = actions.vine_pull_targets(actor)
	elif _selected_action in CombatGrounds.SAND_KINDS and actor != null and actor.is_ally:
		area_targets = _units_in(actor, actions, actions.aim_area(actor, _selected_action, _preview_cell))
	if direct_fire_open:
		snapshot.stand_reach = stand_reach(actor, actions, units)
	for unit: CombatUnit in units:
		if unit == _preview_target or unit in snapshot.stand_reach.targets or unit in sweep_targets or unit in area_targets:
			snapshot.previewed_units.append(unit)
	_fill_highlights(snapshot, actor, actions, mode, facing, direct_fire_open)
	_fill_cover_blocks(snapshot, actor, actions, units, direct_fire_open, facing)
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


## 방향 동작이 지금 가리키는 칸. 효시와 지각 해일은 칸을 눌러 고정하기 전에도 마우스가 올라간 칸을 방향으로 본다(대각 이동 문서 2장).
## 가리키는 칸이 없으면 (-1, -1)이다.
func _facing_cell(actor: CombatUnit, actions: CombatActions) -> Vector2i:
	if (actor == null or not actor.is_ally
			or CombatActionRules.target_mode(_selected_action) != CombatActionRules.TargetMode.FACING):
		return Vector2i(-1, -1)
	if (_preview_cell == Vector2i(-1, -1) and _selected_action in CombatActionRules.FREE_FACING_ACTIONS
			and _can_face(actor, actions, _selected_action, _hover_cell)):
		return _hover_cell
	if _preview_cell == Vector2i(-1, -1) and _selected_action == "whistle" and _hover_cell == Vector2i(-1, -1):
		return _nearest_enemy_cell(actor, actions)
	return _preview_cell


## 마우스가 맵 밖에 있어 효시의 방향이 없을 때 보기로 겨누는 칸. 어디까지 닿는지 처음부터 보이게 한다. 쏠 방향은 누른 칸이 정한다.
## 가려지지 않은 적을 먼저 고르고, 모두 가려졌으면 가장 가까운 적을 고른다.
func _nearest_enemy_cell(actor: CombatUnit, actions: CombatActions) -> Vector2i:
	var nearest: Vector2i = Vector2i(-1, -1)
	var nearest_rank: Vector2i = Vector2i.ZERO
	for unit: CombatUnit in actions.units:
		if unit.is_ally or unit.hit_points <= 0 or not actions.can_whistle(actor, unit.cell):
			continue
		var rank: Vector2i = Vector2i(int(actions.cover_for_unit(actor, unit, "whistle").blocked), actor.cell.distance_squared_to(unit.cell))
		if nearest == Vector2i(-1, -1) or rank < nearest_rank:
			nearest = unit.cell
			nearest_rank = rank
	return nearest


func _can_face(actor: CombatUnit, actions: CombatActions, action: String, facing: Vector2i) -> bool:
	match action:
		"sweep":
			return actions.can_sweep(actor, facing)
		"crust_wave":
			return actions.can_crust_wave(actor, facing)
	return actions.can_whistle(actor, facing)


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
		if not _hover_concentration.is_empty():
			snapshot.action_range_cells = actions.grounds.sand_cells(actor, _hover_concentration)
		elif is_default_mode():
			snapshot.movement_cells.assign(actions.reachable_cells(actor).keys())
			if _hover_action != "" and _preview_path.is_empty():
				snapshot.attack_reach_cells = actions.attack_reach_cells(actor, _hover_action)
		elif _selected_action == "jump":
			snapshot.movement_cells.assign(actions.jump_cells(actor).keys())
		elif _selected_action == "moving_shot":
			snapshot.movement_cells.assign(actions.moving_shot_cells(actor))
		elif facing != Vector2i(-1, -1):
			if _selected_action == "sweep":
				snapshot.action_range_cells = actions.sweep_cells(actor, facing)
				# 절대성공이면 더 닿는 칸은 윤곽으로만 보인다.
				if actor.get_absolute_faces(CombatActionRules.hit_ability(actor, "sweep")) > 0:
					snapshot.attack_reach_cells = actions.sweep_cells(actor, facing, true)
			elif _selected_action == "crust_wave":
				snapshot.action_range_cells = actions.grid.crust_wave_cells(actor.cell, CombatGrid.straight_direction(actor.cell, facing))
			else:
				snapshot.action_range_cells = actions.grid.band_cells(actor.cell, facing)
		elif mode == CombatActionRules.TargetMode.AIM_CELL:
			var aimed: bool = actions.can_aim(actor, _selected_action, _preview_cell)
			var dismissed: CombatGrid.Prop = actions.own_wall_at(actor, _preview_cell) if _selected_action == "rock_wall" else null
			if aimed and (_selected_action == "keystone" or dismissed != null):
				snapshot.preview_prop = actions.grid.prop_at(_preview_cell)
			if aimed and _selected_action == "rock_sled":
				# 고른 아군과, 목적지를 고르기 전에는 갈 수 있는 칸을, 고른 뒤에는 옮겨 갈 길을 보인다.
				var sled_target: CombatUnit = _sled_target(actor, actions)
				snapshot.action_range_cells.assign([_preview_cell])
				snapshot.movement_cells.assign(actions.rock_sled_destinations(sled_target))
				if _sled_destination != Vector2i(-1, -1):
					snapshot.origin = _preview_cell
					snapshot.path = actions.grid.path_to(sled_target, _sled_destination)
			elif aimed and dismissed != null:
				# 해제할 벽과 함께, 벽이 사라지면 열리는 이동 칸(이동 색)과 사선이 열리는 유닛 칸(도달 윤곽)을 보인다.
				var openings: Dictionary = actions.wall_openings(dismissed)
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
			if not actions.jump_reactors(actor, _preview_cell).is_empty():
				snapshot.warning_cells.append(actor.cell)


func _fill_cover_blocks(snapshot: Preview, actor: CombatUnit, actions: CombatActions, units: Array[CombatUnit],
		direct_fire_open: bool, facing: Vector2i) -> void:
	snapshot.direct_fire = direct_fire_open and is_direct_fire_active(actor)
	if not snapshot.direct_fire:
		return
	match CombatActionRules.target_mode(_selected_action):
		CombatActionRules.TargetMode.AIM_CELL:
			# 칸을 고른 뒤에는 폭발이나 기름이 닿는 칸이 action_range_cells다. 가려졌어도 휘말리는 것은 회색으로 두지 않는다.
			var open_cells: Array[Vector2i] = actions.open_aim_cells(actor, _selected_action)
			var is_hidden: Callable = func(cell: Vector2i) -> bool:
				return (cell in open_cells and cell not in snapshot.action_range_cells
					and actions.cover_for_cell(actor, cell, _selected_action).blocked)
			snapshot.blocked_props = actions.get_props().filter(func(prop: CombatGrid.Prop) -> bool: return is_hidden.call(prop.cell))
			snapshot.blocked_units = units.filter(func(unit: CombatUnit) -> bool:
				return not unit.is_ally and unit.hit_points > 0 and not unit.stealthed and is_hidden.call(unit.cell))
			return
		CombatActionRules.TargetMode.FACING:
			if facing != Vector2i(-1, -1):
				snapshot.blocked_units = actions.whistle_band_enemies(actor, facing).filter(func(unit: CombatUnit) -> bool:
					return unit not in snapshot.previewed_units)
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
		# 고른 동작의 명중 능력치·근접 여부를 따른다(활 후려치기는 근접이라 원거리 불리 없음).
		snapshot.attack_preview = actions.grid.attack_preview(actor, _preview_target, _click_action(actor))
		if _selected_action == "shove":
			snapshot.note = _shove_note(actor, actions, _preview_target)
		elif _selected_action == "steel_charge":
			snapshot.note = _steel_charge_note(actor, actions, _preview_target)
			if actions.can_target(actor, _preview_target, "steel_charge"):
				snapshot.chances[_preview_target] = snapshot.attack_preview
	elif _preview_prop != null:
		snapshot.preview_prop = _preview_prop
		if _selected_action == "attack" and actor != null and _preview_prop.kind == "rock":
			snapshot.rock_roll = actions.preview_rock(actor, _preview_prop)
		snapshot.note = _prop_note(actor, actions, _preview_prop, snapshot.rock_roll)
	elif _inspected_unit != null:
		snapshot.inspected_unit = _inspected_unit
	snapshot.show_move_mode = _selected_action == "move" or not _preview_path.is_empty()
	# 걷기 미리보기는 안내를 숨기지만, 도착 칸이 물이면 서기 전에 물 칸 화상 규칙을, 기름 칸이면 미끌거림 안내를,
	# 걷기 경로에 기회 공격이 걸리면 사전 경고를 보인다(#503, #600, #733).
	if _selected_action not in ["jump", "moving_shot"] and not _preview_path.is_empty():
		var walk: CombatActionNote = CombatActionNote.new()
		if _selected_action == "move":
			walk.warn(actions.opportunity_note(actions.move_reactors(actor, _preview_path)))
		for warning: String in [actions.leave_note(actor), actions.water_note(_preview_cell), actions.slip_note(actor, _preview_path)]:
			for line: String in warning.split("\n", false):
				walk.warn(line)
		walk.fact(actions.pickup_note(actor, _preview_path))
		if not walk.text().is_empty():
			snapshot.show_move_mode = false
			snapshot.note = walk
	if not _blocked_reason.is_empty():
		snapshot.show_move_mode = false
		snapshot.target_note = _blocked_reason
	elif _selected_action == "jump":
		snapshot.show_move_mode = false
		snapshot.note = _jump_note(actor, actions)
	elif _selected_action == "moving_shot":
		snapshot.show_move_mode = false
		snapshot.note = _leap_note(actor, actions)
	elif actor != null and actor.is_ally and not actions.busy:
		var chosen: CombatActionNote = _aim_note(snapshot, actor, actions, units, facing_preview, sweep_targets)
		if chosen != null:
			snapshot.note = chosen
	var hovered: Dictionary = actions.floor_loot.item_at(_hover_cell)
	if (not hovered.is_empty() and _preview_target == null and _preview_prop == null
			and _preview_path.is_empty()
			and mode not in [CombatActionRules.TargetMode.AIM_CELL, CombatActionRules.TargetMode.FACING]
			and _selected_action not in ["jump", "moving_shot"]):
		snapshot.show_move_mode = false
		snapshot.target_note = tr("바닥 아이템 · %s") % (actions.loot.describe(hovered) if actions.loot != null else "")


## 칸이나 방향을 겨누는 동작의 안내. 그런 동작이 아니면 null이다.
func _aim_note(snapshot: Preview, actor: CombatUnit, actions: CombatActions, units: Array[CombatUnit],
		facing_preview: bool, sweep_targets: Array[CombatUnit]) -> CombatActionNote:
	match _selected_action:
		"sweep":
			return _sweep_note(snapshot, actor, actions, facing_preview, sweep_targets)
		"whistle":
			return _whistle_note(actor, facing_preview, _preview_cell != Vector2i(-1, -1), sweep_targets)
		"crust_wave":
			return _crust_wave_note(snapshot, actor, actions, _preview_cell != Vector2i(-1, -1), sweep_targets)
		"oil_throw", "oil_bottle", "poison_fog_bottle", "water_bottle":
			var bottle: CombatActionNote = CombatActionNote.of(_selected_action, actor)
			if not actions.can_aim(actor, _selected_action, _preview_cell):
				return bottle.pick(tr("독안개를 깔 칸") if _selected_action == "poison_fog_bottle"
					else tr("물 칸으로 바꿀 칸") if _selected_action == "water_bottle" else tr("기름을 깔 칸"))
			bottle.fact(tr("3×3칸, %d턴") % CombatGrounds.TURNS).confirm(tr("던지기"))
			if _selected_action == "poison_fog_bottle":
				# 던진 사람도 안개에 걸린다. 독에 면역인 유닛은 대상이 아니다.
				var caught: Array[CombatUnit] = _units_in(null, actions, actions.aim_area(actor, _selected_action, _preview_cell)).filter(
					func(unit: CombatUnit) -> bool: return not unit.is_poison_immune())
				bottle.fact(tr("대상: %s") % _names_of(caught))
				if caught.any(func(unit: CombatUnit) -> bool: return unit.is_ally):
					bottle.warn(tr("아군도 걸림"))
			return bottle
		"trick_arrow", "firework_arrow":
			return _arrow_note(snapshot, actor, actions, units, _selected_action, _preview_cell)
		"keystone":
			return _keystone_note(snapshot, actor, actions, _preview_cell)
		"rock_wall":
			return _rock_wall_note(actor, actions)
		"antlion", "sandstorm":
			return _sand_note(actor, actions, _preview_cell)
		"stone_armor":
			return _stone_armor_note(actor, actions, _preview_cell)
		"stone_fairy":
			return _stone_fairy_note(actor, actions, _preview_cell)
		"rock_sled":
			return _rock_sled_note(actor, actions)
		"vine_pull":
			return (CombatActionNote.of("vine_pull", actor).fact(tr("대상 %d명") % actions.vine_pull_targets(actor).size())
				.confirm(tr("끌어오기"), MOUSE_BUTTON_NONE))
	return null


## 바위벽 안내. 빈 땅이면 세우기, 내 바위벽이 있는 칸이면 해제다.
func _rock_wall_note(actor: CombatUnit, actions: CombatActions) -> CombatActionNote:
	var note: CombatActionNote = CombatActionNote.of("rock_wall", actor)
	var walls: int = actions.props.walls_of(actor).size()
	if not actions.can_aim(actor, "rock_wall", _preview_cell):
		if not CombatActionRules.is_ready(actor, "rock_wall"):
			return note.pick(tr("해제할 바위벽"))
		return note.pick(tr("벽을 세울 빈 땅이나 해제할 바위벽") if walls > 0 and actions.can_dismiss_walls(actor) else tr("벽을 세울 빈 땅"))
	if actions.own_wall_at(actor, _preview_cell) != null:
		# 열리는 칸과 유닛은 맵에 칠해지므로 글로 세지 않는다.
		return note.fact(tr("보조 행동 1")).confirm(tr("해제"))
	var limit: int = CombatProps.wall_limit(actor)
	note.fact(tr("내 바위벽 %d/%d") % [mini(walls + 1, limit), limit])
	return note.warn(tr("가장 오래된 벽이 사라짐") if walls >= limit else "").confirm(tr("세우기"))


func _shove_note(actor: CombatUnit, actions: CombatActions, target: CombatUnit) -> CombatActionNote:
	var note: CombatActionNote = CombatActionNote.of("shove", actor)
	if target.is_push_immune():
		return note.warn(tr("보스는 밀리지 않음"))
	if not actions.can_target(actor, target, "shove"):
		return note.warn(tr("벽 모서리가 막힘") if _shove_corner_blocked(actor, actions, target) else tr("밀치기를 사용할 수 없음"))
	var cell: Vector2i = actions.grid.push_destination(actor.cell, target.cell)
	var chance: float = 1.0
	if CombatActionRules.shove_saves(actor, target):
		chance -= CombatActionRules.save_chance(actor, target, "shove")
	note.fact(tr("밀치기 확률 %d%%") % CombatAimTag.percent(chance)).fact(tr("밀치는 방향: %s") % CombatGrid.direction_name(cell - target.cell))
	return _landing(note, actions, target, cell).confirm(tr("밀치기"))


## 밀려난 결과. 아군이 다칠 때만 경고이고, 적이 떨어지거나 다치는 것은 알림이다.
func _landing(note: CombatActionNote, actions: CombatActions, target: CombatUnit, cell: Vector2i) -> CombatActionNote:
	var line: String = actions.shove_landing(target, cell)
	if target.is_ally and (actions.grid.pits.has(cell) or actions.fall_damage(target, cell) > 0):
		return note.warn(line)
	return note.fact(line)


## 주변의 대상이나 대상이 밀려날 칸 사이의 벽 모서리가 막혔는지.
func _shove_corner_blocked(actor: CombatUnit, actions: CombatActions, target: CombatUnit) -> bool:
	return (actor != null and CombatGrid.distance(actor.cell, target.cell) == 1
		and (actions.grid.is_corner_blocked(actor.cell, target.cell)
			or actions.grid.is_corner_blocked(target.cell, CombatGrid.push_destination(actor.cell, target.cell))))


func _steel_charge_note(actor: CombatUnit, actions: CombatActions, target: CombatUnit) -> CombatActionNote:
	var note: CombatActionNote = CombatActionNote.of("steel_charge", actor)
	if not actions.can_target(actor, target, "steel_charge"):
		return note.warn(tr("벽 모서리가 막힘") if actions.grid.is_corner_blocked(actor.cell, target.cell)
			else tr("강철 돌진을 사용할 수 없음"))
	if actions.grid.can_shove(actor, target):
		var cell: Vector2i = actions.grid.push_destination(actor.cell, target.cell)
		_landing(note.fact(tr("명중 시 밀치는 방향: %s") % CombatGrid.direction_name(cell - target.cell)), actions, target, cell)
	else:
		note.warn(tr("보스는 밀리지 않음: 쓰러뜨리면 전진") if target.is_push_immune() else tr("밀칠 칸이 막힘: 쓰러뜨리면 전진"))
	# 전진하는 아군은 대상이 있던 칸에 도착해 그 칸의 아이템을 줍는다 (환경요소 3-5).
	return note.fact(actions.pickup_note(actor, [target.cell])).confirm(tr("돌진"))


func _prop_note(actor: CombatUnit, actions: CombatActions, prop: CombatGrid.Prop,
		roll: CombatProps.RockRoll) -> CombatActionNote:
	var note: CombatActionNote = CombatActionNote.new()
	note.title = tr("바위") if prop.kind == "rock" else tr("바위벽") if prop.kind == "rock_wall" else tr("나무 상자")
	# 남은 내구도는 물체 위 이름표에 있어 여기서 되풀이하지 않는다.
	if _selected_action != "attack" or actor == null:
		return note.warn(tr("기본 공격만 가능"))
	var action: String = CombatActionRules.basic_attack(actor)
	if not actions.can_attack_prop(actor, prop, action):
		var reason: String = actions.unavailable_reason(actor, action)
		if actor.action_left <= 0:
			reason = tr("행동 없음")
		elif actor.is_stunned:
			reason = tr("기절하여 공격 불가")
		elif reason.is_empty():
			reason = (tr("벽 모서리가 막힘") if actions.grid.is_corner_blocked(actor.cell, prop.cell)
				else tr("거리나 높이가 닿지 않음"))
		return note.warn(reason)
	if prop.kind != "rock":
		var ability: CombatUnit.Ability = CombatActionRules.damage_ability(actor, action)
		var roller: CombatUnit = CombatActionRules.damage_roller(actor)
		var sides: int = roller.get_ability_sides(ability)
		var modifier: int = roller.get_ability_modifier(ability)
		var minimum: int = CombatActionRules.prop_damage(actor, action, maxi(1, CombatChecks.step(sides) + modifier))
		var maximum: int = CombatActionRules.prop_damage(actor, action, maxi(1, CombatChecks.highest_value(sides) + modifier))
		return note.fact(tr("피해 %d~%d · 자동 명중") % [minimum, maximum]).confirm(tr("공격"))
	note.fact(tr("%s %d칸 · %s") % [CombatGrid.direction_name(roll.direction), roll.cells.size(), roll.reason])
	for unit: CombatUnit in roll.collisions:
		var landing: String = actions.rock_collision_note(roll, unit)
		var hit: String = ((tr("아군 피해 4: %s") if unit.is_ally else tr("적 피해 4: %s")) % unit.get_display_name()
			+ ("" if landing.is_empty() else " · " + landing))
		if unit.is_ally:
			note.warn(hit)
		else:
			note.fact(hit)
	return note.confirm(tr("굴리기"))


func _jump_note(actor: CombatUnit, actions: CombatActions) -> CombatActionNote:
	var note: CombatActionNote = CombatActionNote.of("jump", actor)
	if _preview_path.is_empty():
		return note.pick(tr("점프할 칸"))
	var cell: Vector2i = _preview_cell
	var fall: int = actions.fall_damage(actor, cell)
	note.fact(tr("이동력 %d") % actions.jump_cells(actor).get(cell, 0))
	note.warn(actions.opportunity_note(actions.jump_reactors(actor, cell)))
	note.warn(tr("낙하 피해 %d") % fall if fall > 0 else "")
	# 점프는 넘어가는 중간 칸에 서지 않으므로 미끌거림은 착지 칸 기준이다(#600).
	for warning: String in [actions.leave_note(actor), actions.water_note(cell), actions.slip_note(actor, [cell])]:
		for line: String in warning.split("\n", false):
			note.warn(line)
	return note.fact(actions.pickup_note(actor, [cell])).confirm(tr("점프"))


## 무빙샷 도약. 이동력을 쓰지 않고 기회 공격도 없으므로 착지 칸의 일만 알린다.
func _leap_note(actor: CombatUnit, actions: CombatActions) -> CombatActionNote:
	var note: CombatActionNote = CombatActionNote.new()
	note.title = CombatActionRules.PASSIVE_NAMES["moving_shot"]
	if _preview_path.is_empty():
		return note.pick(tr("점프할 칸"))
	for warning: String in [actions.leave_note(actor), actions.water_note(_preview_cell), actions.slip_note(actor, _preview_path)]:
		for line: String in warning.split("\n", false):
			note.warn(line)
	return note.fact(actions.pickup_note(actor, _preview_path)).confirm(tr("점프"))


func _sweep_note(snapshot: Preview, actor: CombatUnit, actions: CombatActions, facing_preview: bool,
		sweep_targets: Array[CombatUnit]) -> CombatActionNote:
	var note: CombatActionNote = CombatActionNote.of("sweep", actor)
	if not facing_preview:
		return note.pick(tr("공격할 방향"))
	note.confirm(tr("베기"))
	if sweep_targets.is_empty():
		return note.warn(tr("대상 없음"))
	for target: CombatUnit in sweep_targets:
		snapshot.chances[target] = actions.sweep_preview(actor, target)
	return note.fact(tr("대상 %d명") % sweep_targets.size())


## 효시는 누른 칸이 목표가 아니라 방향만 정하므로, 방향을 고정하기 전에는 그 사실과 띠 안에서 맞을 적 수를 보인다(대각 이동 문서 2장).
func _whistle_note(actor: CombatUnit, facing_preview: bool, locked: bool, sweep_targets: Array[CombatUnit]) -> CombatActionNote:
	var note: CombatActionNote = CombatActionNote.of("whistle", actor)
	if not locked:
		return note.fact(tr("대상 %d명") % sweep_targets.size() if facing_preview else "").pick(tr("쏠 방향"))
	note.confirm(tr("쏘기"))
	if sweep_targets.is_empty():
		return note.warn(tr("대상 없음"))
	note.head(tr("의지 내성 성공률"))
	for target: CombatUnit in sweep_targets:
		note.fact(CombatActionRules.save_chance_text(actor, target, "whistle"))
	return note


## 지각 해일: 도착 칸과 부딪힘은 맵이, 유닛마다의 기절 확률은 그 유닛 위의 표가 보인다. 안내에는 아군이 맞는지만 적는다.
func _crust_wave_note(snapshot: Preview, actor: CombatUnit, actions: CombatActions, locked: bool,
		targets: Array[CombatUnit]) -> CombatActionNote:
	var note: CombatActionNote = CombatActionNote.of("crust_wave", actor)
	for push: CombatActions.WavePush in snapshot.wave_pushes:
		var line: String = _push_result(actions, push)
		if not line.is_empty():
			snapshot.unit_notes[push.unit] = line
		if push.collided:
			snapshot.stun_chances[push.unit] = 1.0 - CombatActionRules.save_chance(actor, push.unit, "crust_wave", push.save_bonus)
	var allies: Array[String] = []
	for unit: CombatUnit in targets:
		if unit.is_ally:
			allies.append(unit.get_display_name())
	if not allies.is_empty():
		note.warn(tr("아군도 맞음: %s") % ", ".join(allies))
	if not locked:
		return note.pick(tr("밀어낼 방향"))
	return note.warn(tr("대상 없음") if targets.is_empty() else "").confirm(tr("밀어내기"))


## 지각 해일이 유닛 하나를 민 결과. 다치지 않고 밀리면 빈 글이다.
func _push_result(actions: CombatActions, push: CombatActions.WavePush) -> String:
	if push.unit.is_push_immune():
		return tr("밀리지 않음")
	var from: Vector2i = push.unit.cell
	var fall: int = 0
	for cell: Vector2i in push.path:
		if actions.grid.pits.has(cell):
			return tr("낙사")
		fall += actions.resolution.fall_damage_from(push.unit, from, cell)
		from = cell
	return tr("낙하 피해 %d") % fall if fall > 0 else ""


## 쐐기돌은 칸을 겨누지만 기본 공격이라 확정 전에 명중률과 유리·불리 요인을 보인다(전투 기획서 4-2).
func _keystone_note(snapshot: Preview, actor: CombatUnit, actions: CombatActions, cell: Vector2i) -> CombatActionNote:
	var note: CombatActionNote = CombatActionNote.of("keystone", actor)
	if not actions.can_aim(actor, "keystone", cell):
		return note.pick(tr("적이나 오브젝트가 있는 칸"))
	note.confirm(tr("던지기"))
	var target: Object = actions.keystone_target(actor, cell)
	if target is CombatUnit:
		snapshot.chances[target as CombatUnit] = actions.grid.attack_preview(actor, target as CombatUnit, "keystone")
		return note
	return note.fact(tr("오브젝트는 자동 명중"))


## 개미지옥과 모래폭풍 안내. 누가 걸리거나 맞을지와 아군이 끼었는지를 시전하기 전에 보인다(마법사 문서).
## 두 번째 집중이면 더 쓰는 마법 슬롯도 알린다.
func _sand_note(actor: CombatUnit, actions: CombatActions, cell: Vector2i) -> CombatActionNote:
	var note: CombatActionNote = CombatActionNote.of(_selected_action, actor)
	if CombatActionRules.second_concentration_slots(actor, _selected_action) > 0:
		note.fact(tr("두 번째 집중: 마법 슬롯 1"))
	var reason: String = actions.sand_reason(actor, _selected_action, cell)
	if not reason.is_empty():
		# 사거리 밖(칸을 고르기 전 포함)은 고를 칸만, 사거리 안인데 막힌 칸은 이유를 덧붙인다.
		return note.warn("" if reason == actions.out_of_range_text(actor, _selected_action) else reason).pick(tr("중심 칸"))
	var caught: Array[CombatUnit] = _units_in(actor, actions, actions.aim_area(actor, _selected_action, cell))
	note.fact(tr("대상: %s") % _names_of(caught))
	var storm: bool = _selected_action == "sandstorm"
	if storm:
		var damage: Vector2i = CombatActionRules.sandstorm_damage_range(actor)
		note.fact(tr("턴 시작 시 피해 %d~%d") % [damage.x, damage.y])
	if caught.any(func(unit: CombatUnit) -> bool: return unit.is_ally):
		note.warn(tr("아군도 맞음") if storm else tr("아군도 걸림"))
	return note.confirm(tr("설치"))


## 그 칸들에 선 유닛. 자기 모래에 영향을 받지 않는 시전자는 뺀다.
func _units_in(caster: CombatUnit, actions: CombatActions, cells: Array[Vector2i]) -> Array[CombatUnit]:
	return actions.units.filter(func(unit: CombatUnit) -> bool:
		return unit != caster and unit.hit_points > 0 and unit.cell in cells)


## 유닛 이름을 한 줄로. 같은 이름은 수로 묶는다.
func _names_of(found: Array[CombatUnit]) -> String:
	var counts: Dictionary[String, int] = {}
	for unit: CombatUnit in found:
		counts[unit.get_display_name()] = counts.get(unit.get_display_name(), 0) + 1
	var names: PackedStringArray = []
	for name: String in counts:
		names.append(name if counts[name] == 1 else "%s ×%d" % [name, counts[name]])
	return ", ".join(names) if not names.is_empty() else tr("없음")


## 모래갑옷 안내. 사거리 안의 아군인데 고를 수 없으면 그 이유(이미 걸림, 높이 차)를 보인다.
func _stone_armor_note(actor: CombatUnit, actions: CombatActions, cell: Vector2i) -> CombatActionNote:
	var note: CombatActionNote = CombatActionNote.of("stone_armor", actor)
	var reason: String = actions.stone_armor_reason(actor, cell)
	if not reason.is_empty():
		return note.warn("" if reason == tr("%d칸 안의 아군만 고를 수 있음") % CombatActionRules.aim_range(actor, "stone_armor") else reason).pick(tr("아군 (본인 포함)"))
	var target: CombatUnit = actions.grid.unit_at(cell)
	return note.fact(tr("%s AC %d → %d") % [target.get_display_name(), actions.grid.armor_class(target),
		actions.grid.armor_class(target) + CombatActionRules.stone_armor_bonus(actor)]).confirm(tr("사용"))


## 돌멩이 요정 안내. 고를 수 없는 칸이면 그 이유(높이 차, 빈 칸 아님)를 보인다.
func _stone_fairy_note(actor: CombatUnit, actions: CombatActions, cell: Vector2i) -> CombatActionNote:
	var note: CombatActionNote = CombatActionNote.of("stone_fairy", actor)
	var reason: String = "" if cell == Vector2i(-1, -1) else actions.stone_fairy_reason(actor, cell)
	if cell == Vector2i(-1, -1) or not reason.is_empty():
		return note.warn(reason).pick(tr("빈 칸"))
	return note.confirm(tr("소환"))


## 바위 썰매 안내. 대상과 목적지를 고르는 순서를 보이고, 목적지를 고르면 옮겨 가는 걸음 수를 보인다(마법사 문서).
func _rock_sled_note(actor: CombatUnit, actions: CombatActions) -> CombatActionNote:
	var note: CombatActionNote = CombatActionNote.of("rock_sled", actor)
	var target: CombatUnit = _sled_target(actor, actions)
	if target == null:
		return note.pick(tr("옮길 아군 (본인 포함)"))
	note.fact(tr("대상: %s") % target.get_display_name())
	if _sled_destination == Vector2i(-1, -1):
		return note.pick(tr("도착할 칸"))
	return note.fact(tr("%d칸 이동") % actions.grid.path_to(target, _sled_destination).size()).confirm(tr("옮기기"))


## 두 화살의 안내. 칸을 고르기 전에는 고를 칸을, 고른 뒤에는 확률과 맞는 유닛을 보인다.
func _arrow_note(snapshot: Preview, actor: CombatUnit, actions: CombatActions, units: Array[CombatUnit],
		action: String, cell: Vector2i) -> CombatActionNote:
	var note: CombatActionNote = CombatActionNote.of(action, actor)
	if not actions.can_aim(actor, action, cell):
		return note.pick(tr("조준할 칸"))
	note.confirm(tr("쏘기"))
	if action == "trick_arrow":
		var target: CombatUnit = actions.grid.unit_at(cell)
		if target != null and target.hit_points > 0:
			snapshot.chances[target] = actions.grid.attack_preview(actor, target, action)
			note.warn(tr("아군을 조준 중") if target.is_ally else "")
		note.fact("" if actor.has_upgrade("trick_arrow") else tr("삐끗 17%  물 33%  화염 50%"))
		return note.fact(tr("화염: 나무가 타서 길이 열림") if actions.grid.is_tree(cell) else "")
	var area: Array[Vector2i] = actions.aim_area(actor, action, cell)
	var chances: Array[String] = []
	var hits_ally: bool = false
	for unit: CombatUnit in units:
		if unit.hit_points > 0 and unit.cell in area:
			chances.append(CombatActionRules.save_chance_text(actor, unit, action, actions.grid.phalanx_save_bonus(unit)))
			hits_ally = hits_ally or unit.is_ally
	if chances.is_empty():
		note.warn(tr("대상 없음"))
	else:
		note.head(tr("민첩 내성 성공률"))
	for line: String in chances:
		note.fact(line)
	note.warn(tr("아군도 맞음") if hits_ally else "")
	return note.fact(tr("나무가 타서 길이 열림") if area.any(func(area_cell: Vector2i) -> bool: return actions.grid.is_tree(area_cell)) else "")
