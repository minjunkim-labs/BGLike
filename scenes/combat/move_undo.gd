class_name CombatMoveUndo
extends RefCounted
## 주사위를 굴리기 전의 이동 취소 (docs/design/combat/combat.md 5-5 이동 취소).
## 이동마다 앞뒤 상태를 통째로 적어 두고, 지금 상태가 마지막 이동을 마친 그대로일 때만 되돌린다.
## 그래서 공격이나 스킬처럼 상태를 바꾸는 일이 하나라도 있었으면 따로 막지 않아도 취소할 수 없다.
## 저장하지 않는다. 이어하기를 하면 그전 이동은 취소할 수 없다.


## 아군의 이동 한 번.
class Step extends RefCounted:
	var actor: CombatUnit
	## 이동하기 전의 상태. 주사위를 굴렸거나 누가 쓰러진 이동이면 비어 있고, 되돌릴 수 없다.
	var before: Dictionary = {}
	var after: Dictionary = {}


var _actions: CombatActions
var _steps: Array[Step] = []
var _start: Dictionary = {}


func bind(actions: CombatActions) -> void:
	_actions = actions
	clear()


func clear() -> void:
	_steps.clear()
	_start = {}


## 이동 명령을 실행하기 직전에 부른다. 그사이 다른 일이 있었으면 앞의 이동들은 더 취소할 수 없다.
func begin() -> void:
	_start = _state()
	if not _steps.is_empty() and _steps.back().after != _start:
		_steps.clear()


## 이동을 마친 뒤에 부른다.
func finish(actor: CombatUnit) -> void:
	var step: Step = Step.new()
	step.actor = actor
	step.after = _state()
	# 쓰러진 유닛은 턴 순서에서 빠진다.
	if step.after.rolls == _start.rolls and step.after.turn == _start.turn:
		step.before = _start
	else:
		_steps.clear()
	_steps.append(step)
	_start = {}


func can_undo(actor: CombatUnit) -> bool:
	return _is_latest(actor) and not _steps.back().before.is_empty()


## 방금 한 일이 주사위를 굴린 이동이라 취소할 수 없는지. 까닭을 보일 때 쓴다.
func is_locked(actor: CombatUnit) -> bool:
	return _is_latest(actor) and _steps.back().before.is_empty()


## 마지막 이동 하나를 되돌린다. can_undo()를 먼저 확인한다. 걷기·점프·무빙샷이 바꾸는 것만 다시 쓴다.
func undo() -> void:
	var state: Dictionary = _steps.pop_back().before
	var units: Array[CombatUnit] = _actions.units
	for index: int in range(units.size()):
		if units[index].save_state(units) != state.units[index]:
			units[index].load_state(state.units[index], units)
	_actions.grounds.load_entries(state.grounds, units)
	_actions.floor_loot.load_state(state.floor_loot)
	# 낙하로 쓰러졌다가 부활하면 쓰러진 시전자의 시계도 정리된다.
	_actions.status_clock.load_slots(state.clock_slots, units)


## 마지막 이동이 actor의 것이고 그 뒤로 아무 일도 없었는지.
func _is_latest(actor: CombatUnit) -> bool:
	return actor != null and not _steps.is_empty() and _steps.back().actor == actor and _steps.back().after == _state()


## 조작하는 유닛을 바꾸기만 한 것은 다른 일로 보지 않는다. 바꾼 유닛의 턴 시작 효과가 무엇이든 바꿨으면 상태가 달라진다.
func _state() -> Dictionary:
	var units: Array[CombatUnit] = _actions.units
	var turn: Dictionary = _actions.turns.save_state(units)
	var state: Dictionary = _actions.save_state()
	state["units"] = units.map(func(unit: CombatUnit) -> Dictionary: return unit.save_state(units))
	state["turn"] = [turn.order, turn.round, turn.group]
	state["rolls"] = _actions.dice.rolls
	return state.duplicate(true)
