class_name CombatPresentation
extends Node2D
## 전투 연출 어댑터. 속도 계수, 단일 리플레이 음소거 게이트, 시그널→SFX/VFX 라우팅,
## 이동·공격·주사위 애니메이션 훅, 유닛 위 피드백 팝업 배치를 한 곳에서 맡는다.

## 유닛 이동·연출 시간의 전체 속도(#516 5절). 1보다 작으면 느려진다. 플레이로 조정하는 곳은 이 상수 하나다.
## 피해 팝업·주사위·HUD 시간과 Engine.time_scale에는 적용하지 않는다.
const PRESENTATION_SPEED: float = 0.7
const MOVE_STEP_TIME: float = 0.09
## 화살이 날아가는 기본 속도(논리 px/초)와 가장 짧고 긴 비행 시간(기본값). 거리가 달라도 빠르기가 같아 보인다.
const ARROW_SPEED: float = 450.0
const ARROW_FLIGHT_MIN: float = 0.08
const ARROW_FLIGHT_MAX: float = 0.24
## 정의에 arrow_point가 없는 직사 유닛의 화살 출발점(오른쪽을 보는 유닛 그림의 px).
const DEFAULT_ARROW_POINT: Vector2 = Vector2(48, 32)
## 궁수 화살 도트(공용 팔레트, 손으로 찍음, #1014).
const ARROW_TEXTURE: Texture2D = preload("res://scenes/combat/art/effects/arrow/arrow.png")
## 곡사 투사체(쐐기돌)의 비행 시간(기본값).
const LOB_FLIGHT_TIME: float = 0.3
## 두 장짜리 공격(풋내기 야만인과 엄마 거미를 뺀 적, 돌멩이 요정)과 활 후려치기의 기본 시간. 준비는 길게, 타격은 짧게 두고 닿은 자세로 잠깐 멈춘 뒤 돌아온다.
const WINDUP_TIME: float = 0.22
const STRIKE_TIME: float = 0.06
const STRIKE_HOLD_TIME: float = 0.2
const RETURN_TIME: float = 0.12
## 준비하며 물러서는 거리와 때리며 대상 쪽으로 나가는 거리(논리 px). 쏘는 유닛은 나가지 않고 쏜 뒤 조금 밀린다.
const WINDUP_STEP: float = 2.0
const STRIKE_STEP: float = 6.0
const SHOT_RECOIL_STEP: float = 1.5
## 여러 장으로 휘두르며 대상 쪽으로 나가는 거리(논리 px). 무기가 짧아 제자리에서는 대상에 못 미치는 유닛만 적는다.
## 그림이 이미 발을 내디디므로 STRIKE_STEP보다 짧다.
const SWING_STEPS: Dictionary[String, float] = {"novice_barbarian": 4.0, "mother_spider": 4.0}
## 굴림을 기다리는 동안의 숨쉬기 반 박자(초)와 결과가 나온 뒤 힘을 모으며 물러서는 거리(논리 px).
const BREATH_TIME: float = 0.18
const BREATH_STEP: float = 0.5
const GATHER_STEP: float = 1.0
## 굴림을 기다리는 여러 장 공격의 준비. 주사위가 구르는 동안 무기를 들고(5장), 메기거나 겨누고(0장), 끝까지 당기거나 치켜든다(1장).
## 장마다 [그림 번호, 시작하는 때]이고 때는 구르는 시간에 대한 비율이다. 마지막 장에서는 CHARGE_LEAN만큼 조금씩 물러선다.
const CHARGE_FRAMES: Array[Array] = [[5, 0.0], [0, 0.2], [CombatUnit.SWING_RAISED_FRAME, 0.65]]
const CHARGE_LEAN: float = 1.0
## 굴림 없이 쏘는 유닛이 시위를 당기거나 지팡이를 치켜드는 기본 시간. 0.12초 만에 쏘면 당기는 것이 보이지 않는다.
const SHOT_CHARGE_TIME: float = 0.2
## 밀리거나 끌려가는 유닛이 한 칸을 미끄러지는 기본 시간.
const GLIDE_STEP_TIME: float = 0.07
## 휘두르기 연출이 없는 동작 중 대상 쪽으로 몸을 내미는 동작. 나머지는 공격 그림을 한 번 보인다.
const PUSH_ACTIONS: Array[String] = ["shove"]
## 지각 해일의 물결이 발밑을 지날 때 몸이 들리는 높이(논리 px).
const WAVE_LIFT: float = 12.0
const FEEDBACK_RISE: float = 8.0
## 팝업 아래쪽 끝과 HP 바(상태가 있으면 아이콘 줄) 위쪽 끝 사이.
const FEEDBACK_GAP: float = 2.0
## 여러 칸을 걷는 유닛은 칸마다 한두 프레임 멈춘다. 이보다 오래 멈추면 팝업의 자리를 다시 본다.
const SETTLE_FRAMES: int = 3
## 팝업 숫자 앞에 붙는 아이콘(16×16의 0.5배, CombatPopup.ICON_SIZE). 상태와 뜻이 같은 것과 모래폭풍은 상태 아이콘(CombatUnit.status_icon)을 쓴다.
const POPUP_ICONS: Array[String] = ["heal", "phalanx", "aegisal", "halt", "slowed", "action", "bonus_action", "poison_cleared", "burn_cleared"]
## 화면이 옮겨 가는 동안 HUD가 지나는 자리를 나눠 재는 수.
const SHIFT_PARTS: int = 6
## 화면이 흔들려도 팝업이 HUD나 화면 끝에 닿지 않게 더 비워 두는 거리(논리 화면 px). 가장 센 흔들림과 같다. 더 크면 HUD 사이의 좁은 자리를 못 쓴다.
const SHAKE_ROOM: float = maxi(CombatHitEffects.SHAKE_CRITICAL, CombatHitEffects.SHAKE_DOWN)
## 머리 위 반응 아이콘(#1043, docs/design/pixel-art.md 반응 아이콘). 규칙은 바꾸지 않고 표시만 한다.
const REACTION_ICON_DIR: String = "res://scenes/combat/art/icons/reactions/"
## alert와 question은 지금 띄우는 때가 없다. 명중과 빗나감은 팝업, 타격 효과, 소리로 알린다.
const REACTION_ICONS: Array[String] = ["alert", "shock", "question", "sweat"]
## 기본 시간(초). 전체 속도 계수로 늘어나도 1초 안에 사라진다.
const REACTION_TIME: float = 0.6
const REACTION_POP_TIME: float = 0.06
const REACTION_FADE_TIME: float = 0.15
const REACTION_RISE: float = 2.0
## 아이콘 왼쪽 아래 모서리(말풍선 꼬리 쪽)는 유닛 중심 오른쪽에 둔다. 높이는 HP 막대(get_status_label_y() + 4) 위 1px이고,
## 상태 아이콘이 있으면 그 줄(get_status_label_y() - 5) 위 1px이다. 머리에 붙여야 뒤 칸 유닛과 덜 겹친다.
const REACTION_ANCHOR_X: float = 4.0
const REACTION_BAR_GAP_Y: float = -3.0
const REACTION_STATUS_GAP_Y: float = 6.0
## HP가 최대의 이 비율 이하로 처음 내려가면 땀방울을 띄운다.
const LOW_HIT_POINT_RATIO: float = 0.3
## 보스 이름표 색(#1044). 유닛 팔레트의 밝은 노랑 #FFE59A.
const NAMEPLATE_COLOR: Color = Color("ffe59a")

## 호스트(Battle)로부터 연출 어댑터가 조회·위임하는 콜백 묶음.
class HostCallbacks extends RefCounted:
	var is_replaying: Callable
	var is_waiting_for_start: Callable
	var get_units: Callable
	var get_stage: Callable
	var show_enemy_action: Callable
	var follow_turn_tile: Callable
	## 턴 이동이 남은 만큼 화면 속 맵이 옮겨 갈 거리(논리 화면 px, #1119).
	var camera_shift: Callable
	## 화면 끝 초상이 차지하는 자리. 턴 이동이 남은 거리를 받는다(#1119).
	var edge_mark_rects: Callable
	## 화면 흔들림이 지금 맵을 옮긴 거리(논리 화면 px).
	var shake_offset: Callable
	## 마지막 적일 수 있는 유닛이 쓰러졌다. 둘째 인자는 쓰러지는 그림이 지금 시작되는지다. 거짓이면 시작될 때 다시 부른다.
	var on_victory_downed: Callable


var _actions: CombatActions
var _map: CombatMap
var _hud: CombatTurnHud
var _dice_view: CombatDiceRollView
var _sounds: CombatSounds
var _hit_effects: CombatHitEffects
var _callbacks: HostCallbacks = HostCallbacks.new()
## 팔랑크스가 켜져 있는 유닛의 instance id(#1024). 꺼져 있다가 켜지는 순간에만 팝업을 띄운다.
var _phalanx_on: Dictionary[int, bool] = {}
## false면 다음 refresh_phalanx()가 팝업 없이 지금 상태만 기록한다. 스테이지를 새로 만들 때 false가 된다.
var _phalanx_seeded: bool = false
## 지금 HP가 낮아 땀방울을 띄운 유닛의 instance id(#1043).
## 이어하기 재실행에서도 기록해서 재실행이 끝난 뒤 같은 반응을 다시 띄우지 않는다.
var _low_units: Dictionary[int, bool] = {}
## 방금 빗나간 공격의 반대쪽(오른쪽 1, 왼쪽 -1). `빗나감`이 잔상과 같은 쪽으로 비켜나게 한다.
var _miss_side: float = 1.0
## 칼을 치켜들거나 시위를 당기고 있는 유닛과 겨눈 자리. 굴림이 끝나면 내려치거나 쏜다(animate_roll).
var _raised: CombatUnit
var _raised_destination: Vector2
var _enemy_shot: CombatAimView
## 활 후려치기로 치켜들었는가. 활을 쏘지 않고 휘두른다.
var _raised_bash: bool = false
## 몸을 젖히거나 내미는 중인 유닛의 instance id와 그 Tween.
var _poses: Dictionary[int, Tween] = {}
## 밀리거나 끌려가는 중인 유닛의 instance id. 이 동안 전투 화면은 유닛을 칸에 바로 놓지 않는다.
var _gliding: Dictionary[int, bool] = {}
## 다시 놓는 중이라 아직 자리가 없는 팝업.
var _unplaced: Array[CombatPopup] = []
## 팝업이 떠 있는 동안 살피는, 유닛마다 보이는 상태의 수.
var _icon_counts: Dictionary[int, int] = {}
## 바위 연출이 이미 옮긴 유닛의 instance id와 마지막 칸. 판정이 뒤따라 한 칸씩 옮겨 그 칸에 닿을 때까지 다시 미끄러뜨리지 않는다.
var _carried: Dictionary[int, Vector2i] = {}
## 결과가 아직 나오지 않은 굴림과 시작한 프레임. 결과보다 먼저 끌려가거나 팝업이 뜨지 않게 한다.
var _open_rolls: Dictionary[CombatDiceRoll, int] = {}
## 밀치는 몸이 대상에 닿기까지의 타이머. 밀린 유닛은 그때부터 미끄러지고 `저항`도 그때 뜬다.
var _touch: SceneTreeTimer
## 맞은 순간의 멈춤이 끝나기까지의 타이머. 맞으며 밀린 유닛은 그때부터 미끄러진다.
var _hitstop: SceneTreeTimer
## 치켜든 몸이 젖힌 거리. 숨쉬기는 이 자리를 중심으로 한다.
var _raised_lean: Vector2 = Vector2.ZERO
## 휩쓸기를 시전한 유닛이 처음 내려칠 때 보일 베기 효과.
var _pending_sweep: Callable
static var _reaction_textures: Dictionary[String, Texture2D] = {}


## 기본 시간(초)을 전체 속도로 늘린 값.
static func duration(base: float) -> float:
	return base / PRESENTATION_SPEED


## 기본 fps를 전체 속도로 늦춘 값.
static func fps(base: float) -> float:
	return base * PRESENTATION_SPEED


func bind(actions: CombatActions, turns: CombatTurns, map: CombatMap, hud: CombatTurnHud,
		dice_view: CombatDiceRollView, sounds: CombatSounds, hit_effects: CombatHitEffects,
		callbacks: HostCallbacks) -> void:
	_actions = actions
	_map = map
	_hud = hud
	_dice_view = dice_view
	_sounds = sounds
	_hit_effects = hit_effects
	_callbacks = callbacks if callbacks != null else HostCallbacks.new()

	actions.feedback.connect(_on_feedback)
	actions.icon_feedback.connect(_on_icon_feedback)
	actions.summoned.connect(_on_summoned)
	actions.healed.connect(_on_healed)
	actions.damaged.connect(_on_damaged)
	actions.critical_hit.connect(_on_critical_hit)
	actions.downed.connect(_on_downed)
	actions.self_used.connect(_on_self_used)
	actions.swept.connect(_on_swept)
	actions.status_applied.connect(_on_status_applied)
	actions.status_ticked.connect(_on_status_ticked)
	actions.oil_ignited.connect(_on_oil_ignited)
	actions.exploded.connect(_on_exploded)
	actions.struck.connect(_on_struck)
	actions.prop_impacted.connect(_on_prop_impacted)
	actions.prop_raised.connect(_on_prop_raised)
	actions.displaced.connect(_on_displaced)
	actions.gestured.connect(_on_gestured)
	dice_view.settled.connect(_on_roll_settled)
	actions.acted.connect(_on_acted)
	actions.reaction_requested.connect(_on_reaction_requested)
	actions.movement_animation = animate_movement
	actions.jump_animation = animate_jump
	actions.attack_animation = animate_attack
	actions.bash_animation = animate_bash
	actions.cell_attack_animation = animate_cell_attack
	actions.prop_animation = animate_prop
	actions.wave_animation = animate_wave
	actions.roll_animation = animate_roll
	actions.counter_animation = animate_counter
	actions.changed.connect(_on_actions_changed)
	turns.turn_started.connect(on_turn_started)


func _is_muted() -> bool:
	return _callbacks.is_replaying.is_valid() and bool(_callbacks.is_replaying.call())


func _units() -> Array[CombatUnit]:
	var result: Array[CombatUnit] = []
	if _callbacks.get_units.is_valid():
		result.assign(_callbacks.get_units.call())
	return result


## 진영이 바뀌는 턴 시작 신호음. 전투 준비 중과 이어하기 재실행에서는 내지 않는다.
func on_turn_started(unit: CombatUnit) -> void:
	if _is_muted():
		return
	if _callbacks.is_waiting_for_start.is_valid() and bool(_callbacks.is_waiting_for_start.call()):
		return
	_sounds.turn_started(unit)


func _on_feedback(unit: CombatUnit, text: String) -> void:
	if _is_muted() or not await _arrived(unit):
		return
	show_feedback(unit, text, _feedback_obstacles())


func _on_icon_feedback(unit: CombatUnit, icon: String, text: String) -> void:
	if _is_muted() or not await _arrived(unit):
		return
	show_feedback(unit, text, _feedback_obstacles(), icon)
	if icon == "stone_armor":
		_hit_effects.play_stone_armor(unit)


## 팝업이 피할 자리. 남아 있는 판정 창도 덮지 않는다.
func _feedback_obstacles() -> Array[Rect2]:
	var obstacles: Array[Rect2] = _hud.feedback_obstacles()
	var window: Rect2 = _dice_view.window_rect()
	if window.has_area():
		obstacles.append(window)
	return obstacles


func _on_summoned(unit: CombatUnit) -> void:
	if _is_muted():
		return
	_hit_effects.play_land(_map.map_to_surface(unit.cell))


func _on_healed(unit: CombatUnit, amount: int) -> void:
	if not _is_low(unit):
		_low_units.erase(unit.get_instance_id())
	if _is_muted():
		return
	show_feedback(unit, str(amount), _feedback_obstacles(), "heal")
	_sounds.play(&"heal")
	_hit_effects.play_heal(unit)


func _on_damaged(target: Object) -> void:
	var unit: CombatUnit = target as CombatUnit
	var newly_low: bool = (unit != null and unit.hit_points > 0 and _is_low(unit)
		and not _low_units.has(unit.get_instance_id()))
	if newly_low:
		_low_units[unit.get_instance_id()] = true
	# 기다리는 사이 다음 피해가 시작될 수 있어, 무엇이 준 피해인지, 방어막이 다 막았는지 먼저 적어 둔다.
	var ticking: String = _actions.resolution.ticking
	var shielded: bool = _actions.resolution.shielded
	if _is_muted() or (unit != null and not await _arrived(unit)):
		return
	_sounds.play_hit(target, ticking, shielded)
	if newly_low:
		show_reaction(unit, "sweat")


func _on_critical_hit(_target: CombatUnit) -> void:
	if _is_muted():
		return
	_sounds.play_critical()
	_hit_effects.shake(CombatHitEffects.SHAKE_CRITICAL)


func _on_downed(unit: CombatUnit) -> void:
	if _is_muted():
		return
	# 밀려난 칸에서 쓰러지면 서 있던 자리부터 그 칸까지 미끄러지며 쓰러진다. 유닛은 이미 사라졌으므로 잔상이 대신 서서 기다린다.
	var at: Vector2 = _map.map_to_surface(unit.cell)
	var slides: bool = _gliding.has(unit.get_instance_id())
	var ghost: Sprite2D = _hit_effects.leave_ghost(unit, unit.position + Vector2(0, unit.floor_offset_y) if slides else at)
	if slides or not _fresh_rolls(unit).is_empty():
		# 승리는 바로 확정하고, 마지막 일격의 슬로모션은 쓰러지는 순간에 맞춘다.
		if _callbacks.on_victory_downed.is_valid():
			_callbacks.on_victory_downed.call(unit, false)
		if not await _released(unit):
			if is_instance_valid(ghost):
				ghost.queue_free()
			return
	# 바로 옆(8칸)에 선 같은 편 유닛이 놀란다.
	for other: CombatUnit in _units():
		if (other != unit and other.is_ally == unit.is_ally and other.hit_points > 0
				and maxi(absi(other.cell.x - unit.cell.x), absi(other.cell.y - unit.cell.y)) == 1):
			show_reaction(other, "shock")
	if _callbacks.on_victory_downed.is_valid():
		_callbacks.on_victory_downed.call(unit, true)
	_sounds.play(&"downed")
	_hit_effects.play_down(ghost, at, duration(GLIDE_STEP_TIME) if slides else 0.0)
	_hit_effects.shake(CombatHitEffects.SHAKE_DOWN)


func _on_self_used(actor: CombatUnit, action: String) -> void:
	if _is_muted():
		return
	if action == "holy_veil":
		_sounds.play(&"shield")
		_hit_effects.play_shield(actor)
	elif action == "mana_potion":
		_sounds.play(&"heal")
	elif action == "battle_cry":
		_sounds.play(&"shout")
		for unit: CombatUnit in _units():
			if unit.hit_points > 0 and unit.battle_cry_source == actor:
				_hit_effects.play_buff(unit)


## 휩쓸기의 베기 효과와 흔들림. 여러 장으로 휘두르는 유닛이면 칼을 처음 내려칠 때까지 미룬다.
func _on_swept(actor: CombatUnit, facing: Vector2i, around: bool, wide: bool) -> void:
	if _is_muted():
		return
	_pending_sweep = func() -> void:
		_hit_effects.play_sweep(actor, _map.map_to_local(facing) - _map.map_to_local(actor.cell), around, wide)
		_hit_effects.shake(CombatHitEffects.SHAKE_SWEEP)
	if not (_actions.busy and actor.has_swing()):
		_play_pending_sweep()


func _play_pending_sweep() -> void:
	if _pending_sweep.is_valid():
		_pending_sweep.call()
	_pending_sweep = Callable()


## 동작이 끝났는데도 치켜든 채면(대상이 사라짐) 때리지 않고 자세를 푼다. 대상이 없는 휩쓸기는 여기서 베기 효과를 보인다.
func _on_actions_changed() -> void:
	if _actions.is_over():
		_clear_enemy_shot()
	if _actions.busy:
		return
	_carried.clear()
	if _actions.is_over():
		_pending_sweep = Callable()
	_play_pending_sweep()
	_lower_swing()


## 치켜든 칼이나 당긴 시위를 때리거나 쏘지 않고 내린다.
func _lower_swing() -> void:
	_clear_enemy_shot()
	_drop_raised()


func _drop_raised() -> void:
	if is_instance_valid(_raised):
		_drop_pose(_raised)
	_raised = null


## 적이 누구를 쏘려는지 그 아군의 발밑 칸과 머리 위 화살표로 짚는다. 화살이 닿으면 지운다.
func _show_enemy_shot(target: CombatUnit) -> void:
	if _enemy_shot == null:
		_enemy_shot = CombatAimView.new()
		_enemy_shot.mark_color = CombatAimView.DANGER_COLOR
		add_child(_enemy_shot)
	_enemy_shot.mark_above(_map.map_to_surface(target.cell) + Vector2(0, target.overhead_rect().position.y - target.floor_offset_y))
	_map.show_enemy_aim(target.cell)


func _clear_enemy_shot() -> void:
	if _enemy_shot != null:
		_enemy_shot.clear()
	_map.show_enemy_aim(Vector2i(-1, -1))


## 하던 몸짓을 끊고 제자리에 선다.
func _drop_pose(unit: CombatUnit) -> void:
	_kill_pose(unit)
	unit.pose_offset = Vector2.ZERO
	unit.cancel_attack()


func _kill_pose(unit: CombatUnit) -> void:
	var pose: Tween = _poses.get(unit.get_instance_id())
	if pose != null:
		pose.kill()
	_poses.erase(unit.get_instance_id())


func _new_pose(unit: CombatUnit) -> Tween:
	_kill_pose(unit)
	var pose: Tween = unit.create_tween()
	_poses[unit.get_instance_id()] = pose
	return pose


## 화면에서 유닛의 몸이 향할 방향. 겨눈 자리가 제자리면 움직이지 않는다.
static func _toward(actor: CombatUnit, destination: Vector2) -> Vector2:
	var from: Vector2 = actor.position + Vector2(0, actor.floor_offset_y) + CombatUnit.frame_offset(CombatUnit.BODY_POINT)
	return (destination - from).normalized()


## 유닛의 몸 가운데(맵 좌표).
static func body_of(unit: CombatUnit) -> Vector2:
	return unit.position + unit.body_center()


## 밀리거나 끌려가는 중인가. 이 동안은 칸이 아니라 미끄러지는 자리에 보인다.
func is_gliding(unit: CombatUnit) -> bool:
	return _gliding.has(unit.get_instance_id())


## 이 유닛이 방금(이번 프레임에) 시작한 굴림. 지금 알리는 일은 이 굴림의 결과이고, 먼저 차례를 기다리던 굴림과는 관계없다.
## 바위가 이미 낭떠러지로 옮긴 유닛은 충돌 굴림을 기다리지 않고 떨어진다.
func _fresh_rolls(unit: CombatUnit) -> Array[CombatDiceRoll]:
	var rolls: Array[CombatDiceRoll] = []
	if _actions.grid.pits.has(unit.cell) and not is_gliding(unit):
		return rolls
	for roll: CombatDiceRoll in _open_rolls:
		if roll.includes(unit) and _open_rolls[roll] == Engine.get_process_frames():
			rolls.append(roll)
	return rolls


func _is_open(roll: CombatDiceRoll) -> bool:
	return _open_rolls.has(roll)


static func _is_running(timer: SceneTreeTimer) -> bool:
	return timer != null and timer.time_left > 0.0


## 옮겨질 유닛이 움직여도 될 때까지, 곧 방금 시작한 굴림이 결과를 보이고 밀치는 몸이 닿고 맞은 순간의 멈춤이 끝날 때까지 기다린다.
## 기다리는 사이 유닛이 사라지거나 맵이 바뀌면 false다.
func _released(unit: CombatUnit) -> bool:
	var generation: int = _map.revision
	var rolls: Array[CombatDiceRoll] = _fresh_rolls(unit)
	while _is_running(_touch) or _is_running(_hitstop) or rolls.any(_is_open):
		await get_tree().process_frame
		if not is_instance_valid(unit) or generation != _map.revision:
			return false
	return true


## 방금 시작한 굴림이 결과를 보이고 밀치는 몸이 닿고 유닛이 칸에 닿을 때까지 기다린다. 기다리는 사이 유닛이 사라지거나 맵이 바뀌면 false다.
func _arrived(unit: CombatUnit) -> bool:
	var id: int = unit.get_instance_id()
	var generation: int = _map.revision
	var rolls: Array[CombatDiceRoll] = _fresh_rolls(unit)
	while _gliding.has(id) or _is_running(_touch) or rolls.any(_is_open):
		await get_tree().process_frame
		if not is_instance_valid(unit) or generation != _map.revision:
			return false
	return true


## 앞선 밀림이 끝난 뒤에 다음 움직임을 시작한다. 겨눈 자리가 미끄러지는 중간이 되지 않는다.
func _glides_done() -> void:
	while not _gliding.is_empty():
		await get_tree().process_frame


## 밀리거나 끌려간 유닛을 떠난 자리에서 새 칸까지 미끄러뜨린다. 연출이 이미 옮겨 놓은 착지(도약·회피)는 그대로 둔다.
func _on_displaced(unit: CombatUnit) -> void:
	var id: int = unit.get_instance_id()
	var shown: Vector2 = unit.position + Vector2(0, unit.floor_offset_y)
	if _carried.has(id):
		if _carried[id] == unit.cell:
			_carried.erase(id)
		return
	if _is_muted() or _gliding.has(id) or shown.is_equal_approx(_map.map_to_surface(unit.cell)):
		return
	_gliding[id] = true
	var generation: int = _map.revision
	if not await _released(unit):
		if generation == _map.revision:
			_gliding.erase(id)
		return
	# 기다리는 사이 한 번 더 옮겨졌을 수 있으므로 지금 칸으로 간다.
	var steps: float = maxf(1.0, CombatGrid.distance(_map.local_to_map(unit.position), unit.cell))
	var tween: Tween = unit.create_tween().set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	var time: float = duration(GLIDE_STEP_TIME) * steps
	_map.slide_unit(tween, unit, unit.cell, time)
	# 유닛이 사라지면 Tween은 끝났다는 신호 없이 무효가 된다.
	while tween.is_valid() and tween.is_running():
		await get_tree().process_frame
	if generation != _map.revision:
		return
	_gliding.erase(id)
	if is_instance_valid(unit):
		_map.place_unit(unit, unit.cell)


## 밀치기는 몸을 대상 쪽으로 내밀고, 시전과 신호는 공격 그림을 한 번 보인다. 판정은 기다리지 않는다.
func _on_gestured(actor: CombatUnit, cell: Vector2i, action: String) -> void:
	# 다시 실행할 때도 방향은 저장하는 상태라 그대로 바꾼다.
	actor.face_toward(_map.map_to_local(cell))
	if _is_muted():
		return
	var destination: Vector2 = _map.map_to_surface(cell) + CombatUnit.frame_offset(CombatUnit.BODY_POINT)
	if action not in PUSH_ACTIONS:
		_play_cast(actor, action)
		return
	var toward: Vector2 = _toward(actor, destination)
	_drop_pose(actor)
	_touch = get_tree().create_timer(duration(STRIKE_TIME * 3.0), false)
	var pose: Tween = _new_pose(actor)
	pose.tween_property(actor, "pose_offset", -toward * WINDUP_STEP, duration(STRIKE_TIME * 2.0))
	pose.tween_property(actor, "pose_offset", toward * STRIKE_STEP, duration(STRIKE_TIME))
	pose.tween_interval(duration(STRIKE_HOLD_TIME))
	pose.tween_property(actor, "pose_offset", Vector2.ZERO, duration(RETURN_TIME))


## 피해 없이 부리는 동작의 몸짓. 공격 그림을 한 번 보이고 돌아온다.
func _play_cast(actor: CombatUnit, action: String) -> void:
	_drop_pose(actor)
	actor.play_attack()
	if action == "spawn" and actor.has_swing():
		# 내리꽂는 그림은 갓 태어난 새끼를 찌르는 것처럼 보인다. 몸을 낮춘 첫 장만 보인다.
		actor.set_swing_frame(0, true)
		var crouch: Tween = _new_pose(actor)
		crouch.tween_interval(duration(WINDUP_TIME + STRIKE_HOLD_TIME))
		crouch.tween_callback(actor.cancel_attack)
		return
	if actor.has_swing():
		return
	actor.set_swing_frame(CombatUnit.SIMPLE_RAISED_FRAME, true)
	var pose: Tween = _new_pose(actor)
	pose.tween_interval(duration(WINDUP_TIME * 0.5))
	pose.tween_callback(actor.set_swing_frame.bind(CombatUnit.SIMPLE_STRIKE_FRAME, true))
	pose.tween_interval(duration(STRIKE_HOLD_TIME))
	pose.tween_callback(actor.cancel_attack)


func _on_roll_settled(roll: CombatDiceRoll) -> void:
	_open_rolls.erase(roll)
	# 결과가 나오면 때리기 직전에 힘을 모은다.
	if is_instance_valid(roll.roller) and roll.roller == _raised:
		if not _is_simple(_raised, _raised_bash):
			_raised.set_swing_frame(CombatUnit.SWING_RAISED_FRAME, true)
		_raised_lean = -_toward(_raised, _raised_destination) * _charge_lean(_raised, _raised_bash)
		_raised_lean -= _toward(_raised, _raised_destination) * GATHER_STEP
		_breathe(_raised)


## 치켜든 채 굴림을 기다리는 동안 한 텍셀씩 오르내린다. 멈춘 그림처럼 보이지 않는다.
func _breathe(actor: CombatUnit) -> void:
	var lean: Vector2 = _raised_lean.snapped(Vector2.ONE * BREATH_STEP)
	actor.pose_offset = lean
	var breath: Tween = _new_pose(actor).set_loops()
	breath.tween_interval(BREATH_TIME)
	breath.tween_callback(actor.set.bind("pose_offset", lean + Vector2(0, BREATH_STEP)))
	breath.tween_interval(BREATH_TIME)
	breath.tween_callback(actor.set.bind("pose_offset", lean))


func _on_status_applied(target: CombatUnit, kind: String) -> void:
	if _is_muted():
		return
	_hit_effects.play_status(_map.map_to_surface(target.cell), kind)
	target.flash_status(kind)


func _on_status_ticked(unit: CombatUnit, kind: String, _amount: int) -> void:
	if _is_muted():
		return
	_hit_effects.play_status(_map.map_to_surface(unit.cell), kind)


func _on_oil_ignited(cells: Array[Vector2i]) -> void:
	if _is_muted():
		return
	_sounds.play(&"fire_burst")
	for cell: Vector2i in cells:
		_hit_effects.play_ignite(_map.map_to_surface(cell))


## 폭죽 화살이 터진다. 내성굴림이 이어지는 동안 화살이 어디에 떨어졌는지 보인다.
func _on_exploded(cells: Array[Vector2i]) -> void:
	if _is_muted():
		return
	_on_oil_ignited(cells)
	_hit_effects.shake(CombatHitEffects.SHAKE_SWEEP)


func _on_prop_impacted(cell: Vector2i, broken: bool) -> void:
	if _is_muted():
		return
	var kind: String = _map.prop_impact(cell, broken)
	if broken:
		_sounds.play_break(kind)
	# 맞은 상자와 바위벽은 피해·소리와 같은 순간부터 흔들린다. 바위는 굴러가는 연출이 따로 있다.
	var prop: CombatGrid.Prop = _actions.grid.prop_at(cell)
	if not broken and prop != null and prop.kind != "rock":
		_map.animate_prop(prop, null, func() -> bool: return true)


func _on_prop_raised(prop: CombatGrid.Prop) -> void:
	if _is_muted():
		return
	_map.raise_prop(prop)
	_sounds.play(&"wall_rise")


## 소리는 몸짓에 맞춘다. 밀치기는 몸이 닿고 굴림이 끝난 순간, 효시는 화살을 놓는 순간에 난다.
func _on_acted(unit: CombatUnit, action: String) -> void:
	if _is_muted():
		return
	var generation: int = _map.revision
	if action == "shove":
		while _is_running(_touch) or not _open_rolls.is_empty():
			await get_tree().process_frame
	elif action == "whistle" and unit.has_swing():
		await get_tree().create_timer(duration(unit.swing_time(0, unit.swing_strike_frame())), false).timeout
	if generation == _map.revision:
		_sounds.play_action(action)


## 적의 턴 중에 플레이어에게 묻는 창이 뜬다.
func _on_reaction_requested(_kind: String, _prompt: String) -> void:
	if not _is_muted():
		_sounds.play(&"reaction_alert")


## 타격 섬광·히트스톱·빗나감 잔상(#559). 이어하기 재실행에서는 피해 팝업·피격음처럼 생략한다.
func _on_struck(attacker: CombatUnit, target: CombatUnit, cell: Vector2i, hit: bool) -> void:
	if _is_muted():
		return
	if not hit:
		_miss_side = CombatHitEffects.away(attacker, target)
		_sounds.play(&"miss")
		_hit_effects.play_miss(attacker, target)
	elif target == null:
		_hit_effects.play_hit(attacker, null, _map.map_to_surface(cell) + Vector2(0, -8))
	else:
		_hit_effects.play_hit(attacker, target, body_of(target))
		# 맞은 순간의 멈춤이 끝난 뒤에 밀려난다.
		_hitstop = get_tree().create_timer(duration(CombatHitEffects.HITSTOP_TIME), false)


func animate_movement(unit: CombatUnit, cell: Vector2i) -> void:
	var destination: Vector2 = _map.map_to_local(cell)
	# 다시 실행할 때도 방향은 저장하는 상태라 그대로 바꾼다.
	if _is_muted():
		unit.face_toward(destination)
		return
	if _callbacks.show_enemy_action.is_valid():
		await _callbacks.show_enemy_action.call()
	await _glides_done()
	_drop_pose(unit)
	unit.face_toward(destination)
	_sounds.play(CombatSounds.step_cue(_actions.grid, _callbacks.get_stage.call(), cell))
	unit.is_moving = true
	var tween: Tween = create_tween().set_parallel()
	var step_time: float = duration(MOVE_STEP_TIME)
	_map.slide_unit(tween, unit, cell, step_time)
	tween.tween_property(unit, "body_offset_y", -3.0, step_time / 2.0)
	tween.tween_property(unit, "body_offset_y", 0.0, step_time / 2.0).from(-3.0).set_delay(step_time / 2.0)
	await tween.finished
	_map.place_unit(unit, cell)
	unit.body_offset_y = 0.0
	unit.is_moving = false
	if _callbacks.follow_turn_tile.is_valid():
		_callbacks.follow_turn_tile.call(unit, cell)


## 이동을 취소하기 직전. 서 있던 자리에 잔상을 남겨 어디에서 돌아갔는지 보인다.
func leave_undone(unit: CombatUnit) -> void:
	_drop_pose(unit)
	_hit_effects.play_afterimage(unit)


## 이동을 취소한 직후. 되돌아온 자리에서 팔랑크스가 다시 켜져도 새로 켜진 것으로 알리지 않는다.
func settle_undone(unit: CombatUnit) -> void:
	_phalanx_seeded = false
	if not _is_low(unit):
		_low_units.erase(unit.get_instance_id())


func animate_jump(unit: CombatUnit, cell: Vector2i) -> void:
	var destination: Vector2 = _map.map_to_local(cell)
	if _is_muted():
		unit.face_toward(destination)
		return
	if _callbacks.show_enemy_action.is_valid():
		await _callbacks.show_enemy_action.call()
	await _glides_done()
	var step_duration: float = duration(MOVE_STEP_TIME * 2.0)
	var apex: float = -float(_map.tile_set.tile_size.y)
	_drop_pose(unit)
	unit.face_toward(destination)
	_sounds.play(&"jump")
	unit.is_moving = true
	var tween: Tween = create_tween().set_parallel()
	_map.slide_unit(tween, unit, cell, step_duration)
	tween.tween_property(unit, "body_offset_y", apex, step_duration / 2.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tween.tween_property(unit, "body_offset_y", 0.0, step_duration / 2.0).from(apex).set_delay(step_duration / 2.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	await tween.finished
	_map.place_unit(unit, cell)
	unit.body_offset_y = 0.0
	unit.is_moving = false
	if _callbacks.follow_turn_tile.is_valid():
		_callbacks.follow_turn_tile.call(unit, cell)
	_sounds.play(&"land")
	_hit_effects.play_land(_map.map_to_surface(cell))


## 대상 쪽으로 무기를 치켜들고 멈춘다. 때리거나 쏘는 것은 굴림이 끝난 뒤다(animate_roll).
func animate_attack(actor: CombatUnit, target: CombatUnit) -> void:
	await _animate_raise(actor, target, false)


## 궁수의 활 후려치기. 화살을 쏘지 않고 활을 치켜들었다가 대상 쪽으로 나가며 휘두른다.
func animate_bash(actor: CombatUnit, target: CombatUnit) -> void:
	await _animate_raise(actor, target, true)


## 명중굴림이 없는 반격. 굴림을 기다리지 않고 한 번에 휘두른다.
func animate_counter(actor: CombatUnit, target: CombatUnit) -> void:
	await _animate_raise(actor, target, false, false)
	await _strike()


## rolls가 참이면 이어서 굴림이 온다. 아군의 굴림은 주사위가 보이므로 자세를 다 잡기를 기다리지 않고 구르는 동안 잡는다.
func _animate_raise(actor: CombatUnit, target: CombatUnit, bash: bool, rolls: bool = true) -> void:
	if _is_muted():
		actor.face_toward(body_of(target))
		return
	if not actor.is_ally and not bash and _shoots(actor):
		_lower_swing()
		_show_enemy_shot(target)
	if _callbacks.show_enemy_action.is_valid():
		await _callbacks.show_enemy_action.call()
	await _glides_done()
	if is_instance_valid(actor) and is_instance_valid(target):
		await _raise_swing(actor, body_of(target), bash, rolls and actor.is_ally)


## 여러 장으로 휘두르지 않는 공격인가. 두 장(준비, 타격)과 몸의 움직임으로 보인다.
static func _is_simple(actor: CombatUnit, bash: bool) -> bool:
	return bash or not actor.has_swing()


## 앞선 공격 자세를 거둔 뒤 대상 쪽으로 칼을 치켜들거나 시위를 당기고 멈춘다.
func _raise_swing(actor: CombatUnit, destination: Vector2, bash: bool = false, during_roll: bool = false) -> void:
	_drop_raised()
	var left: float = actor.swing_time_left()
	if left > 0.0:
		await get_tree().create_timer(duration(left), false).timeout
	while is_instance_valid(actor) and _is_posing(actor):
		await get_tree().process_frame
	if not is_instance_valid(actor):
		return
	actor.face_toward(destination)
	actor.play_attack(bash)
	_raised_lean = Vector2.ZERO
	if during_roll or (not _is_simple(actor, bash) and _shoots(actor)):
		_raised = actor
		_raised_destination = destination
		_raised_bash = bash
		var time: float = CombatDiceRollView.TUMBLE_TIME if during_roll else duration(SHOT_CHARGE_TIME)
		_charge(actor, time)
		if not during_roll:
			await get_tree().create_timer(time, false).timeout
		return
	if _is_simple(actor, bash):
		actor.set_swing_frame(CombatUnit.SIMPLE_RAISED_FRAME, true)
		_raised_lean = -_toward(actor, destination) * WINDUP_STEP
		_new_pose(actor).tween_property(actor, "pose_offset", _raised_lean, duration(WINDUP_TIME * 0.5))
	else:
		await get_tree().create_timer(duration(actor.swing_time(0, CombatUnit.SWING_RAISED_FRAME)), false).timeout
		if not is_instance_valid(actor):
			return
		actor.set_swing_frame(CombatUnit.SWING_RAISED_FRAME, true)
	_raised = actor
	_raised_destination = destination
	_raised_bash = bash
	await get_tree().create_timer(duration(WINDUP_TIME if _is_simple(actor, bash)
		else actor.swing_time(CombatUnit.SWING_RAISED_FRAME, CombatUnit.SWING_RAISED_FRAME + 1)), false).timeout
	if is_instance_valid(actor) and actor == _raised:
		_breathe(actor)


## 자세를 다 잡았을 때 대상 반대쪽으로 젖힌 거리.
static func _charge_lean(actor: CombatUnit, bash: bool) -> float:
	return WINDUP_STEP if _is_simple(actor, bash) else CHARGE_LEAN


## time초에 걸쳐 자세를 잡는다. 그림을 차례로 넘기고 한 텍셀씩 물러서며, 다 잡은 뒤에도 기다리면 숨을 쉰다.
func _charge(actor: CombatUnit, time: float) -> void:
	var back: Vector2 = -_toward(actor, _raised_destination)
	var steps: int = roundi(_charge_lean(actor, _raised_bash) / BREATH_STEP)
	var pose: Tween = _new_pose(actor)
	var lean_from: float = 0.0
	if _is_simple(actor, _raised_bash):
		actor.set_swing_frame(CombatUnit.SIMPLE_RAISED_FRAME, true)
	else:
		for index: int in range(CHARGE_FRAMES.size()):
			var next: float = CHARGE_FRAMES[index + 1][1] if index + 1 < CHARGE_FRAMES.size() else -1.0
			if index == 0:
				actor.set_swing_frame(CHARGE_FRAMES[0][0], true)
			else:
				pose.tween_callback(actor.set_swing_frame.bind(CHARGE_FRAMES[index][0], true))
			if next >= 0.0:
				pose.tween_interval(time * (next - float(CHARGE_FRAMES[index][1])))
			lean_from = CHARGE_FRAMES[index][1]
	for step: int in range(1, steps + 1):
		pose.tween_interval(time * (1.0 - lean_from) / (steps + 1))
		pose.tween_callback(actor.set.bind("pose_offset", (back * BREATH_STEP * step).snapped(Vector2.ONE * BREATH_STEP)))
	pose.tween_callback(_on_charged.bind(actor, back * BREATH_STEP * steps))


func _on_charged(actor: CombatUnit, lean: Vector2) -> void:
	if actor == _raised:
		_raised_lean = lean
		_breathe(actor)


func _is_posing(unit: CombatUnit) -> bool:
	var pose: Tween = _poses.get(unit.get_instance_id())
	return pose != null and pose.is_running()


## 치켜든 칼을 내려치거나 겨눈 것을 쏜다. 칼이 닿는 그림이 나오는 순간이나 화살·쐐기돌이 닿는 순간에 돌아가므로
## 뒤따르는 피해·소리·흔들림이 그 순간에 맞는다.
func _strike() -> void:
	await _deliver()
	_clear_enemy_shot()


func _deliver() -> void:
	var actor: CombatUnit = _raised
	var bash: bool = _raised_bash
	_raised = null
	if not is_instance_valid(actor):
		return
	var destination: Vector2 = _raised_destination
	if _is_simple(actor, bash):
		await _strike_simple(actor, destination, bash)
		return
	if _shoots(actor):
		# 물러섰던 몸은 쏘는 동안 천천히 돌아온다.
		_new_pose(actor).tween_property(actor, "pose_offset", Vector2.ZERO, duration(RETURN_TIME))
	else:
		_kill_pose(actor)
		actor.pose_offset = Vector2.ZERO
	var first: int = CombatUnit.SWING_RAISED_FRAME + 1
	var strike: int = actor.swing_strike_frame()
	actor.set_swing_frame(first)
	_step_swing(actor, destination, first, strike)
	if strike > first:
		await get_tree().create_timer(duration(actor.swing_time(first, strike)), false).timeout
		if not is_instance_valid(actor):
			return
		actor.set_swing_frame(strike)
	_play_pending_sweep()
	await _shoot(actor, destination)


## 내려치는 동안 SWING_STEPS만큼 나가 타격 장에서 가장 가깝고, 그 장이 끝나면 무기를 거두며 돌아온다.
func _step_swing(actor: CombatUnit, destination: Vector2, first: int, strike: int) -> void:
	var step: float = SWING_STEPS.get(actor.get_art_id(), 0.0)
	if step == 0.0:
		return
	var pose: Tween = _new_pose(actor)
	pose.tween_property(actor, "pose_offset", _toward(actor, destination) * step, duration(actor.swing_time(first, strike)))
	pose.tween_interval(duration(actor.swing_time(strike, strike + 1)))
	pose.tween_property(actor, "pose_offset", Vector2.ZERO, duration(RETURN_TIME))


## 두 장짜리 공격의 타격. 붙어서 때리는 유닛은 몸을 내밀어 가장 나간 순간에 닿고, 쏘는 유닛은 쏜 뒤 조금 밀린다.
## 닿은 자세로 잠깐 멈췄다가 제자리로 돌아온다. 돌아오는 것은 표시만이라 판정이 기다리지 않는다.
func _strike_simple(actor: CombatUnit, destination: Vector2, bash: bool) -> void:
	var toward: Vector2 = _toward(actor, destination)
	var shoots: bool = not bash and _shoots(actor)
	var pose: Tween = _new_pose(actor)
	actor.set_swing_frame(CombatUnit.SIMPLE_STRIKE_FRAME, true)
	pose.tween_property(actor, "pose_offset", -toward * SHOT_RECOIL_STEP if shoots else toward * STRIKE_STEP, duration(STRIKE_TIME))
	pose.tween_interval(duration(STRIKE_HOLD_TIME))
	pose.tween_property(actor, "pose_offset", Vector2.ZERO, duration(RETURN_TIME))
	pose.tween_callback(actor.cancel_attack)
	_play_pending_sweep()
	if shoots:
		await _shoot(actor, destination)
	else:
		await get_tree().create_timer(duration(STRIKE_TIME), false).timeout


## 아군의 굴림과 여럿이 함께 하는 굴림만 보인다(CombatDiceRoll.is_shown). 이어하기로 다시 실행하는 굴림은 보이지 않는다.
## 칼을 치켜들거나 시위를 당기고 기다리던 유닛은 굴림이 끝나면 내려치거나 쏜다. 공격보다 먼저 시작한 배경 굴림이 끝나는 것은 기다리던 굴림이 아니다.
func animate_roll(roll: CombatDiceRoll) -> void:
	if _is_muted():
		return
	var raised: CombatUnit = _raised
	if roll.is_shown():
		_open_rolls[roll] = Engine.get_process_frames()
		await _dice_view.play(roll)
	if raised == null or raised != _raised:
		return
	if _actions.is_over():
		# 굴리는 중에 전투를 포기했다. 결과를 적용하지 않으므로 내려치거나 쏘지 않는다.
		_pending_sweep = Callable()
		_lower_swing()
		return
	await _strike()


## 빈 칸을 겨눈 화살 연출.
func animate_cell_attack(actor: CombatUnit, cell: Vector2i) -> void:
	var destination: Vector2 = _map.map_to_surface(cell) + Vector2(0, -8)
	if _is_muted():
		actor.face_toward(destination)
		return
	await animate_attack_at(actor, destination)


## 상자·바위 공격과 바위 굴림 연출. 맵 세대가 바뀌어 중단되면 false를 돌려 새 세대 상태를 보존한다.
func animate_prop(actor: CombatUnit, prop: CombatGrid.Prop, roll: CombatProps.RockRoll) -> bool:
	var destination: Vector2 = _map.map_to_surface(prop.cell) + Vector2(0, -8)
	if _is_muted():
		actor.face_toward(destination)
		return true
	var generation: int = _map.revision
	if not actor.is_ally and _shoots(actor):
		_map.show_enemy_aim(prop.cell)
	await animate_attack_at(actor, destination)
	if generation != _map.revision:
		return false
	if _actions.is_over() or roll == null:
		return true
	await _map.animate_prop(prop, roll, func() -> bool: return not _actions.is_over())
	if generation != _map.revision:
		return false
	for step: CombatProps.RockStep in roll.steps:
		if step.push and is_instance_valid(step.target):
			_carried[step.target.get_instance_id()] = step.push_cell
	return true


## 지각 해일. 땅이 굽이쳐 나가며 위에 선 유닛을 들어 올리고, 물결이 줄 끝 칸에 닿으면 돌아온다. 이어서 피해와 밀림이 나온다.
func animate_wave(actor: CombatUnit, cells: Array[Vector2i]) -> void:
	if _is_muted() or cells.is_empty():
		return
	var generation: int = _map.revision
	await get_tree().create_timer(duration(WINDUP_TIME), false).timeout
	if generation != _map.revision:
		return
	_sounds.play(&"wall_rise")
	_map.play_crust_wave(actor.cell, cells)
	_hit_effects.shake(CombatHitEffects.SHAKE_CRITICAL)
	var step_time: float = CombatHitEffects.crust_wave_step_time()
	for cell: Vector2i in cells:
		var unit: CombatUnit = _actions.grid.unit_at(cell)
		if unit == null:
			continue
		var lift: Tween = unit.create_tween()
		lift.tween_interval(step_time * (CombatGrid.distance(actor.cell, cell) - 0.5))
		lift.tween_property(unit, "body_offset_y", -WAVE_LIFT, step_time * 0.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		lift.tween_property(unit, "body_offset_y", 0.0, step_time * 0.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	await get_tree().create_timer(step_time * CombatGrid.distance(actor.cell, cells[-1]), false).timeout


## 굴림 없이 한 자리를 치거나 쏜다.
func animate_attack_at(actor: CombatUnit, destination: Vector2) -> void:
	await _glides_done()
	await _raise_swing(actor, destination)
	if _actions.is_over():
		# 당기는 사이에 전투를 포기했으면 쏘지 않는다.
		_lower_swing()
		return
	await _strike()


## 화살이 distance(논리 px)를 날아가는 기본 시간.
static func arrow_flight(distance: float) -> float:
	return clampf(distance / ARROW_SPEED, ARROW_FLIGHT_MIN, ARROW_FLIGHT_MAX)


static func _shoots(actor: CombatUnit) -> bool:
	var definition: Dictionary = CombatUnitDefinitions.for_unit(actor.kind, actor.is_ally)
	return definition.has("lob_effect") or bool(definition.get("direct_fire", false))


## 투사체가 떠나는 활이나 지팡이의 자리(유닛이 선 칸의 윗면에서).
static func muzzle(actor: CombatUnit, to_left: bool) -> Vector2:
	var definition: Dictionary = CombatUnitDefinitions.for_unit(actor.kind, actor.is_ally)
	return CombatUnit.frame_offset(definition.get("lob_point", definition.get("arrow_point", DEFAULT_ARROW_POINT)), to_left)


## 그림 속 화살이나 쐐기돌이 있던 자리에서 투사체를 날리고 닿을 때까지 기다린다. 쏘지 않는 유닛이면 바로 돌아간다.
func _shoot(actor: CombatUnit, destination: Vector2) -> void:
	var definition: Dictionary = CombatUnitDefinitions.for_unit(actor.kind, actor.is_ally)
	var surface: Vector2 = actor.position + Vector2(0, actor.floor_offset_y)
	if definition.has("lob_effect"):
		await _hit_effects.lob(surface + muzzle(actor, actor.facing_left), destination,
			definition["lob_effect"], duration(LOB_FLIGHT_TIME))
		return
	if not bool(definition.get("direct_fire", false)):
		return
	_sounds.play(&"bow_shot")
	# 오른쪽을 향한 16×5 도트 화살(위아래 대칭). 유닛처럼 0.5배로 그리고, 왼쪽은 회전으로 뒤집힌다.
	var arrow: Sprite2D = Sprite2D.new()
	arrow.name = "Arrow"
	arrow.texture = ARROW_TEXTURE
	arrow.scale = Vector2(0.5, 0.5)
	arrow.material = CombatUnit.UNIT_ART_MATERIAL
	arrow.z_index = 1
	arrow.position = surface + muzzle(actor, actor.facing_left)
	arrow.rotation = (destination - arrow.position).angle()
	arrow.set_meta("origin", arrow.position)
	var arrow_host: Node = get_parent() if get_parent() != null else self
	arrow_host.add_child(arrow)
	var start: Vector2 = arrow.position
	var tween: Tween = create_tween()
	if CombatCover.is_lobbed(actor, _actions.performing_action):
		# 엄폐 위로 넘기는 화살은 곡선으로 난다.
		tween.tween_method(func(progress: float) -> void:
			var next: Vector2 = CombatHitEffects.lob_point(start, destination, progress)
			if next != arrow.position:
				arrow.rotation = (next - arrow.position).angle()
			arrow.position = next, 0.0, 1.0, duration(arrow_flight(start.distance_to(destination))))
	else:
		tween.tween_property(arrow, "position", destination, duration(arrow_flight(start.distance_to(destination))))
	await tween.finished
	arrow.queue_free()


## 현재 화면에 떠 있는 피드백 팝업 목록.
func feedback_popups() -> Array[CombatPopup]:
	var popups: Array[CombatPopup] = []
	for child: Node in get_children():
		if child is CombatPopup:
			popups.append(child as CombatPopup)
	return popups


## 스테이지 전환 시 남아 있는 피드백 팝업을 모두 정리한다.
func clear_feedback() -> void:
	for popup: CombatPopup in feedback_popups():
		popup.free()
	for icon: Sprite2D in reaction_icons():
		icon.free()
	_low_units.clear()
	_gliding.clear()
	_carried.clear()
	_open_rolls.clear()
	_lower_swing()
	for id: int in _poses.keys():
		var unit: CombatUnit = instance_from_id(id) as CombatUnit
		if unit != null:
			_drop_pose(unit)
	_poses.clear()
	var plate: Node = get_node_or_null("Nameplate")
	if plate != null:
		plate.free()
	_phalanx_on.clear()
	_phalanx_seeded = false


## 팔랑크스가 꺼져 있다가 켜진 유닛 머리 위에 팔랑크스 아이콘과 AC 증가량(`+N`)을 한 번 띄운다(#1024, 전투 시스템 기획서 5-3).
## 켜져 있는 동안은 다시 띄우지 않는다. 전투 시작 전·이어하기 재실행·전투 끝·스테이지를 새로 만든 직후에는
## 팝업 없이 상태만 기록한다. 그래서 처음부터 붙어 선 전사와 아군에는 뜨지 않는다.
func refresh_phalanx() -> void:
	var grid: CombatGrid = _actions.grid if _actions != null else null
	var silent: bool = (not _phalanx_seeded or _is_muted() or _actions == null or _actions.is_over()
		or (_callbacks.is_waiting_for_start.is_valid() and bool(_callbacks.is_waiting_for_start.call())))
	_phalanx_seeded = true
	var now: Dictionary[int, bool] = {}
	for unit: CombatUnit in _units():
		var bonus: int = grid.phalanx_bonus(unit) if grid != null else 0
		if bonus <= 0:
			continue
		var id: int = unit.get_instance_id()
		now[id] = true
		if not silent and not _phalanx_on.has(id):
			show_feedback(unit, "+%d" % bonus, _feedback_obstacles(), "phalanx")
	_phalanx_on = now


## 팝업 아이콘 이름(POPUP_ICONS·상태 id)이나 그림 경로(주운 아이템)의 그림.
static func popup_texture(icon: String) -> Texture2D:
	if icon in CombatUnit.STATUS_ICON_ORDER or icon == "sandstorm":
		return CombatUnit.status_icon(icon)
	return load("%s%s.png" % [CombatUnit.POPUP_ICON_DIR, icon] if icon in POPUP_ICONS else icon) as Texture2D


## 유닛 위 피드백 팝업을 만들고 다른 팝업·상태 줄·HUD를 피해 배치한다. icon이 있으면 숫자 앞에 그린다.
func show_feedback(unit: CombatUnit, text: String, obstacles: Array[Rect2] = [], icon: String = "") -> CombatPopup:
	var words: Dictionary[String, String] = {tr("빗나감"): "miss", tr("회피"): "dodge", tr("저항"): "resist", tr("낙사"): "fall"}
	var popup: CombatPopup = CombatPopup.new()
	popup.z_index = 10
	popup.set_meta("feedback_unit", unit.get_instance_id())
	popup.set_meta("feedback_icon", icon)
	# 전투 불능 유닛도 마지막 피해를 표시한다.
	add_child(popup)
	popup.setup(text, CombatPopup.kind_of(text, icon, words), popup_texture(icon) if not icon.is_empty() else null)
	# 반사신경의 회피는 공격자를 모르므로 몸이 향한 반대쪽으로 비켜난다.
	popup.side = _miss_side if popup.kind == "miss" else (1.0 if unit.facing_left else -1.0)
	_place_feedback(unit, popup, obstacles)
	for other: CombatUnit in _standing_units():
		if not _icon_counts.has(other.get_instance_id()):
			_icon_counts[other.get_instance_id()] = other.get_status_icons().size()
	# 같은 프레임에 뒤이어 상태가 걸리거나 유닛이 움직여도 첫 그림부터 맞는다.
	_tend_feedback.call_deferred()
	return popup


func _place_feedback(unit: CombatUnit, popup: CombatPopup, obstacles: Array[Rect2]) -> void:
	# 유닛 그림의 px(논리 0.5px)에 맞춘다.
	popup.position = (_feedback_position(unit, popup, obstacles) / CombatPopup.ART_SCALE).round() * CombatPopup.ART_SCALE
	popup.rise = float(popup.get_meta("feedback_rise", FEEDBACK_RISE))
	popup.set_meta("feedback_anchor", _feedback_anchor(unit))
	popup.set_meta("feedback_panels", _hud.feedback_obstacles())
	popup.show()
	popup.pose()


## 팝업이 따라다니는 유닛의 발밑(뛰어오른 높이 포함).
func _feedback_anchor(unit: CombatUnit) -> Vector2:
	return unit.position + Vector2(0, unit.floor_offset_y + unit.body_offset_y)


func _popups_of(unit: CombatUnit) -> Array[CombatPopup]:
	return feedback_popups().filter(func(popup: CombatPopup) -> bool: return popup.get_meta("feedback_unit") == unit.get_instance_id())


func _standing_units() -> Array[CombatUnit]:
	return _units().filter(func(unit: CombatUnit) -> bool: return unit.hit_points > 0 and unit.visible)


func _process(_delta: float) -> void:
	if feedback_popups().is_empty():
		_icon_counts.clear()
		return
	# 유닛을 옮기는 Tween이 모두 끝난 뒤, 이번 프레임에 그릴 자리를 보고 팝업을 맞춘다.
	create_tween().tween_callback(_tend_feedback)


## 떠 있는 팝업을 유닛에 맞춘다. 팝업은 걷거나 밀리거나 뛰는 대상을 따라다닌다. 지나는 길에 몸이나 HUD에 걸리는 동안만 숨고, 대상이 멈추면 빈자리를 다시 찾는다.
func _tend_feedback() -> void:
	var popups: Array[CombatPopup] = feedback_popups()
	if popups.is_empty():
		return
	var carried: Array[CombatUnit] = []
	for popup: CombatPopup in popups:
		var unit: CombatUnit = instance_from_id(popup.get_meta("feedback_unit")) as CombatUnit
		if unit == null or (unit.hit_points <= 0 and not is_gliding(unit)):
			continue
		var anchor: Vector2 = _feedback_anchor(unit)
		popup.position += anchor - (popup.get_meta("feedback_anchor") as Vector2)
		popup.set_meta("feedback_anchor", anchor)
		if (unit.is_moving or is_gliding(unit)) and unit not in carried:
			carried.append(unit)
	var units: Array[CombatUnit] = _standing_units()
	var unsettled: Array[CombatUnit] = _grown_icons(units)
	var walls: Array[Rect2] = []
	if popups.any(func(popup: CombatPopup) -> bool: return popup.has_meta("feedback_carried")) or not carried.is_empty():
		walls = _feedback_walls(units)
	for popup: CombatPopup in popups:
		var unit: CombatUnit = instance_from_id(popup.get_meta("feedback_unit")) as CombatUnit
		if unit == null or popup.has_meta("feedback_crowded"):
			continue
		var following: bool = unit in carried
		# 맞은 순간에 대상을 보이던 정보창이 같은 프레임에 접히기도 한다. 방금 뜬 팝업이 창 때문에 밀려나 있었으면 다시 놓는다.
		if (popup.is_new() and not following and _hud.feedback_obstacles() != popup.get_meta("feedback_panels")
			and (popup.rise < FEEDBACK_RISE or _is_aside(unit, popup))):
			_add_once(unsettled, unit)
			continue
		if following:
			popup.set_meta("feedback_carried", SETTLE_FRAMES)
		elif popup.has_meta("feedback_carried") and int(popup.get_meta("feedback_carried")) > 0:
			popup.set_meta("feedback_carried", int(popup.get_meta("feedback_carried")) - 1)
			following = true
		elif popup.has_meta("feedback_carried"):
			popup.remove_meta("feedback_carried")
			# 떠난 자리에서 옆으로 밀려났던 팝업은 멈춘 자리에서 다시 머리 위로 간다.
			if _is_aside(unit, popup) or _meets_wall(popup, popup.path_rect(), walls) or units.any(func(other: CombatUnit) -> bool: return other.occupies(popup.path_rect())):
				_add_once(unsettled, unit)
				continue
		var drawn: Rect2 = popup.drawn_rect().grow(1.0)
		var blocked: bool = following and _meets_wall(popup, drawn, walls)
		for other: CombatUnit in units:
			if blocked:
				break
			if other.touches(drawn) or (other.is_moving and other.has_icons_over(drawn)):
				blocked = true
			elif popup.star_rect().has_area() and other.touches(popup.star_rect()):
				popup.drop_star()
			# 휘두르는 그림은 닿기 전에, 멈춰 선 그림은 닿았을 때 한 번 비켜 준다. 지나가는 그림은 지나갈 때까지 숨어서 기다린다.
			if (not following and not other.is_moving and not is_gliding(other) and (blocked or (other.is_acting() and other.occupies(drawn)))
				and not (popup.has_meta("feedback_moved") and popup.get_meta("feedback_moved") == other.get_instance_id())):
				popup.set_meta("feedback_moved", other.get_instance_id())
				_add_once(unsettled, unit)
		popup.visible = not blocked
	for unit: CombatUnit in unsettled:
		_restack_feedback(unit)


## 팝업이 머리 위가 아니라 옆에 있는지.
func _is_aside(unit: CombatUnit, popup: CombatPopup) -> bool:
	return absf(popup.get_rect().get_center().x - unit.head_rect().get_center().x) > SpotSearch.LEAN


func _add_once(units: Array[CombatUnit], unit: CombatUnit) -> void:
	if unit not in units:
		units.append(unit)


## 새 상태 아이콘이 팝업 자리에 생겨 팝업을 다시 놓아야 하는 유닛들. 움직이는 유닛은 멈춘 뒤에 본다.
func _grown_icons(units: Array[CombatUnit]) -> Array[CombatUnit]:
	var unsettled: Array[CombatUnit] = []
	for unit: CombatUnit in units:
		if unit.is_moving or is_gliding(unit):
			continue
		var id: int = unit.get_instance_id()
		var count: int = unit.get_status_icons().size()
		var grown: bool = _icon_counts.has(id) and count > _icon_counts[id]
		_icon_counts[id] = count
		if not grown:
			continue
		var icons: Rect2 = unit.overhead_rect()
		icons.position += unit.position
		for popup: CombatPopup in feedback_popups():
			var target: CombatUnit = instance_from_id(popup.get_meta("feedback_unit")) as CombatUnit
			if target != null and popup.path_rect().grow(1.0).intersects(icons):
				_add_once(unsettled, target)
	return unsettled


## 한 유닛의 팝업을 아래에서부터 차례로 다시 놓는다. 쌓인 순서가 바뀌지 않는다.
func _restack_feedback(unit: CombatUnit) -> void:
	var obstacles: Array[Rect2] = _feedback_obstacles()
	_unplaced = _popups_of(unit)
	for popup: CombatPopup in _popups_of(unit):
		_unplaced.erase(popup)
		_place_feedback(unit, popup, obstacles)


## 흔들림을 뺀 맵의 화면 변환. HUD는 흔들리지 않으므로, 흔들리는 중에 잰 자리는 흔들림이 끝나면 그만큼 어긋난다.
func _steady_canvas() -> Transform2D:
	var canvas: Transform2D = get_global_transform_with_canvas()
	canvas.origin -= _shake()
	return canvas


func _shake() -> Vector2:
	return _callbacks.shake_offset.call() if _callbacks.shake_offset.is_valid() else Vector2.ZERO


## 흔들려도 팝업이 화면 밖으로 나가지 않는 안쪽.
func _steady_view() -> Rect2:
	return get_viewport().get_visible_rect().grow(-SHAKE_ROOM)


## 맵이 화면에서 shift만큼 옮겨 갔을 때의 화면 끝 초상(여백 포함). 자리는 흔들림을 뺀 화면으로 잰다.
func _edge_marks(shift: Vector2) -> Array[Rect2]:
	var marks: Array[Rect2] = []
	if _callbacks.edge_mark_rects.is_valid():
		for mark: Rect2 in _callbacks.edge_mark_rects.call(shift - _shake()):
			marks.append(mark.grow(SHAKE_ROOM))
	return marks


## 팝업이 가리면 안 되는 HUD와 화면 끝 초상, 보이는 상태 아이콘(맵 좌표).
func _feedback_walls(units: Array[CombatUnit]) -> Array[Rect2]:
	var to_map: Transform2D = _steady_canvas().affine_inverse()
	var walls: Array[Rect2] = []
	for panel: Rect2 in _feedback_obstacles():
		walls.append(to_map * panel.grow(SHAKE_ROOM))
	for mark: Rect2 in _edge_marks(Vector2.ZERO):
		walls.append(to_map * mark)
	for unit: CombatUnit in units:
		if not unit.get_status_icons().is_empty():
			walls.append(Rect2(unit.overhead_rect().position + unit.position, unit.overhead_rect().size))
	return walls


func _meets_wall(popup: CombatPopup, area: Rect2, walls: Array[Rect2]) -> bool:
	if not (_steady_canvas().affine_inverse() * _steady_view()).encloses(area):
		return true
	for wall: Rect2 in walls:
		if wall.intersects(area):
			return true
	for other: CombatPopup in feedback_popups():
		if other != popup and other.visible and other.get_meta("feedback_unit") != popup.get_meta("feedback_unit") and other.path_rect().intersects(area):
			return true
	return false


## 유닛 머리 위에 이름표를 hold초(게임 시간, 4배속에서 짧아진다) 띄운 뒤 사라지게 한다(#1044 보스 등장).
func show_nameplate(unit: CombatUnit, text: String, hold: float) -> Label:
	var plate: Label = Label.new()
	plate.name = "Nameplate"
	plate.z_index = 10
	plate.text = text
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plate.theme = preload("res://scenes/ui_theme.tres")
	plate.theme_type_variation = &"ValueLabel"
	plate.add_theme_color_override("font_color", NAMEPLATE_COLOR)
	plate.add_theme_color_override("font_outline_color", CombatUnit.OUTLINE_COLOR)
	plate.add_theme_constant_override("outline_size", 3)
	add_child(plate)
	plate.size = plate.get_combined_minimum_size()
	# HP 막대와 상태 아이콘 줄 위, 머리 위 가운데에 둔다.
	var head: Vector2 = to_local(unit.to_global(
		Vector2(0, unit.floor_offset_y + unit.get_status_label_y() - 8)))
	plate.position = (head - Vector2(plate.size.x / 2.0, plate.size.y)).round()
	plate.modulate.a = 0.0
	var tween: Tween = plate.create_tween()
	tween.tween_property(plate, "modulate:a", 1.0, 0.15)
	tween.tween_interval(hold)
	tween.tween_property(plate, "modulate:a", 0.0, 0.3)
	tween.tween_callback(plate.queue_free)
	return plate


## 팝업의 자리(맵 좌표). 대상의 머리 위 가운데가 기준이고, 유닛의 몸을 덮지 않는 자리 가운데 머리에서 가장 가까운 곳을 고른다.
func _feedback_position(unit: CombatUnit, popup: CombatPopup, obstacles: Array[Rect2]) -> Vector2:
	# 화면이 곧 옮겨 가면 팝업도 맵과 함께 움직인다. 이 콜백이 화면을 바로 옮길 수도 있어 맵 변환보다 먼저 부른다(#1119).
	var shift: Vector2 = _callbacks.camera_shift.call() if _callbacks.camera_shift.is_valid() else Vector2.ZERO
	var canvas: Transform2D = _steady_canvas()
	var to_map: Transform2D = canvas.affine_inverse()
	# 떠나는 화면과 도착한 화면 양쪽에 드는 자리를 찾는다. 겹치는 곳이 팝업보다 좁으면 도착한 화면만 본다.
	var viewport: Rect2 = _steady_view()
	if shift != Vector2.ZERO:
		var arrived: Rect2 = Rect2(viewport.position - shift, viewport.size)
		var shared: Rect2 = viewport.intersection(arrived)
		var needed: Vector2 = (canvas * Rect2(Vector2.ZERO, popup.size + Vector2(CombatPopup.PADDING, FEEDBACK_RISE + CombatPopup.PADDING) * 2.0)).size
		viewport = shared if shared.size.x >= needed.x and shared.size.y >= needed.y else arrived
	# 화면 패널, 화면 끝 초상, 떠 있는 팝업, 보이는 상태 아이콘과 대상 자신의 HP 바는 언제나 피한다.
	var blocked: Array[Rect2] = []
	for obstacle: Rect2 in obstacles:
		var panel: Rect2 = obstacle.grow(SHAKE_ROOM)
		blocked.append(to_map * panel)
		if shift != Vector2.ZERO:
			for part: int in range(1, SHIFT_PARTS + 1):
				blocked.append(to_map * Rect2(panel.position - shift * part / SHIFT_PARTS, panel.size))
	# 화면 끝 초상은 화면이 옮겨 가면 자리가 바뀐다. 지금 자리와 도착한 자리를 피한다.
	for mark: Rect2 in _edge_marks(Vector2.ZERO):
		blocked.append(to_map * mark)
	if shift != Vector2.ZERO:
		for mark: Rect2 in _edge_marks(shift):
			blocked.append(to_map * Rect2(mark.position - shift, mark.size))
	# 같은 대상의 팝업은 이전 팝업 위에 순서대로 쌓는다(#260). 아래 팝업이 움직이는 높이만큼 띄운다.
	var home: Rect2 = unit.head_rect()
	var stacked: Rect2 = Rect2()
	for existing: CombatPopup in feedback_popups():
		if existing == popup or existing in _unplaced:
			continue
		var area: Rect2 = existing.get_rect()
		if existing.get_meta("feedback_unit") == unit.get_instance_id():
			area = area.grow_side(SIDE_TOP, maxf(CombatPopup.PADDING, existing.reach()))
			if not stacked.has_area() or area.position.y < stacked.position.y:
				stacked = area
		else:
			area = area.grow_side(SIDE_TOP, existing.rise)
		blocked.append(area.grow(CombatPopup.PADDING))
	var own_bar: Rect2 = unit.overhead_rect()
	own_bar.position += unit.position
	# 위가 좁으면 자기 HP 바에는 맞닿아도 된다. 쓰러진 대상은 HP 바가 사라져 그 자리까지 내려온다.
	if unit.hit_points > 0:
		blocked.append(own_bar if not unit.get_status_icons().is_empty() else own_bar.grow_side(SIDE_TOP, -1.0))
	var search: SpotSearch = SpotSearch.new()
	search.head_bottom = home.end.y
	search.shapes = unit.body_shapes()
	for other: CombatUnit in _standing_units():
		if other == unit or other.position.distance_to(unit.position) > SpotSearch.NEIGHBOUR:
			continue
		search.shapes.append_array(other.body_shapes())
		search.rivals.append(other.head_rect())
		var bar: Rect2 = other.overhead_rect()
		(search.bars if other.get_status_icons().is_empty() else blocked).append(Rect2(bar.position + other.position, bar.size))
	search.size = popup.size
	popup.restore_star()
	search.star = popup.star_size()
	search.view = to_map * viewport
	# 둘레를 훑을 때는 둘레에 걸리는 것만 본다.
	var around: Rect2 = (home.merge(stacked) if stacked.has_area() else home).grow(SpotSearch.AROUND)
	search.blocked = blocked.filter(func(rect: Rect2) -> bool: return rect.intersects(around))
	var base: Vector2 = Vector2(home.get_center().x - popup.size.x / 2.0, own_bar.position.y - FEEDBACK_GAP - popup.size.y)
	if stacked.has_area():
		search.run(stacked, Vector2(base.x, minf(base.y, stacked.position.y - CombatPopup.PADDING - popup.size.y - 1.0)), true)
	if search.cost == INF:
		search.run(home, base, false)
	if search.bare_cost < search.cost and (search.cost == INF or absf(search.spot.x - base.x) > SpotSearch.LEAN):
		# 별빛까지 들어갈 자리가 없거나, 별빛 때문에 머리 옆으로 더 멀어지면 숫자만 보인다.
		popup.drop_star()
		search.use_bare()
	if search.cost == INF:
		search.run(home, base, false, SpotSearch.FINE_STEP, INF)
	popup.remove_meta("feedback_crowded")
	if search.cost < INF and not stacked.has_area():
		search.hug(base.x)
	if search.cost == INF:
		popup.drop_star()
		search.star = Vector2.ZERO
		search.blocked = blocked
		for other: CombatUnit in _standing_units():
			search.shapes.append_array(other.body_shapes())
		if not search.run_far(home):
			popup.set_meta("feedback_crowded", true)
	popup.set_meta("feedback_rise", search.rise)
	return search.spot if search.cost < INF else to_map * (canvas * base).clamp(viewport.position, viewport.end - (canvas * Rect2(Vector2.ZERO, popup.size)).size)


## 팝업 자리 찾기 한 번. 자리마다 값을 매겨 가장 싼 자리를 고른다. 값은 머리와의 틈에 가로로 비켜난 거리와 흠을 더한 것이다(논리 px).
class SpotSearch extends RefCounted:
	## 훑는 간격. 넓게 훑어 자리가 없으면 좁게 다시 훑는다.
	const STEP: float = 3.0
	const FINE_STEP: float = 2.0
	const REACH: Vector2 = Vector2(48, 48)
	## 가로로 비켜난 거리 1px의 값. 머리 바로 옆은 머리 위에 자리가 없을 때만 쓴다.
	const ASIDE: float = 0.75
	## 머리에서 가로로 이만큼까지는 머리 위로 읽힌다.
	const LEAN: float = 12.0
	## 머리보다 아래로 내려간 거리 1px의 값.
	const BELOW: float = 1.0
	## 떠오르지 못할 때, 다른 유닛의 HP 바를 덮을 때, 다른 유닛의 머리에 더 가까워 그 유닛의 숫자로 보일 때의 흠.
	const STILL: float = 4.0
	const OTHER_BAR: float = 8.0
	const MISTAKEN: float = 12.0
	const FAR: float = 48.0
	## 자리에 걸릴 수 있는 이웃까지의 거리. 이보다 먼 유닛은 보지 않는다.
	const NEIGHBOUR: float = 110.0
	## 머리나 쌓인 팝업에서 팝업이 닿을 수 있는 거리.
	const AROUND: float = 80.0

	var size: Vector2
	## 큰 피해 뒤에 잠깐 터지는 별빛의 크기. 유닛의 몸만 비켜 준다.
	var star: Vector2
	var view: Rect2
	var blocked: Array[Rect2] = []
	## 다른 유닛의 HP 바와 머리.
	var bars: Array[Rect2] = []
	var rivals: Array[Rect2] = []
	var shapes: Array[CombatUnit.ArtShape] = []
	## 대상의 머리 아래쪽 끝. 이보다 내려간 만큼 값을 더한다.
	var head_bottom: float = INF
	var spot: Vector2
	var rise: float = FEEDBACK_RISE
	var cost: float = INF
	## 별빛 없이 숫자만 들어가는 가장 싼 자리.
	var bare_spot: Vector2
	var bare_rise: float = 0.0
	var bare_cost: float = INF

	## home(머리나 아래 팝업) 둘레를 가운데 열에서 바깥 열로, 열마다 base에서 위아래로 훑는다. 막히면 막은 것의 끝까지 건너뛴다. above면 home보다 위만 본다.
	func run(home: Rect2, base: Vector2, above: bool, step: float = STEP, limit: float = FAR) -> void:
		for column: int in range(2 * int(REACH.x / step) + 1):
			var x: float = (column + 1) / 2 * step * (1.0 if column % 2 == 0 else -1.0)
			# 비켜난 값만으로 먼저 찾은 자리보다 비싸면 그 바깥은 볼 것이 없다.
			if absf(x) * ASIDE >= minf(cost, limit):
				return
			for up: bool in ([true] if above else [true, false]):
				var y: float = 0.0
				while y <= REACH.y:
					var at: Vector2 = base + Vector2(x, -y if up else y)
					var gap: float = _gap(Rect2(at, size), home)
					var way: float = _try(at, gap + absf(x) * ASIDE, gap, limit, up)
					y += maxf(CombatPopup.ART_SCALE, way) if way > 0.0 else step

	## 머리 둘레가 모두 막혔다(유닛이 창 뒤에 있음). 화면 안에서 머리에 가장 가까운 빈자리를 쓴다. 그것도 없으면 몸은 보지 않고 false를 돌려준다.
	func run_far(home: Rect2) -> bool:
		for crowded: bool in [false, true]:
			if crowded:
				shapes = []
			for y: float in range(ceili(view.position.y), floori(view.end.y), 8):
				for x: float in range(ceili(view.position.x), floori(view.end.x), 8):
					var gap: float = _gap(Rect2(Vector2(x, y), size), home)
					_try(Vector2(x, y), gap, gap, INF, true)
			if cost < INF:
				return not crowded
		return false

	## 고른 자리에서 막힐 때까지 x(머리 위 가운데) 쪽으로 붙인다. 옆에 뜬 숫자가 나무나 이웃의 것으로 보이지 않게 한다.
	func hug(x: float) -> void:
		while absf(spot.x - x) > LEAN:
			var next: Vector2 = Vector2(move_toward(spot.x, x, CombatPopup.ART_SCALE), spot.y)
			var area: Rect2 = Rect2(next, size).grow_individual(CombatPopup.PADDING, 1.0 + rise, CombatPopup.PADDING, 1.0)
			if _way_out(area, true) > 0.0 or _hits(bars, area) or (star != Vector2.ZERO and _covers_body(Rect2(next + (size - star) / 2.0, star).grow(1.0))):
				return
			spot = next

	func use_bare() -> void:
		star = Vector2.ZERO
		spot = bare_spot
		rise = bare_rise
		cost = bare_cost

	func _gap(rect: Rect2, home: Rect2) -> float:
		return Vector2(maxf(0.0, maxf(home.position.x - rect.end.x, rect.position.x - home.end.x)),
			maxf(0.0, maxf(home.position.y - rect.end.y, rect.position.y - home.end.y))).length()

	## at의 값을 매겨 더 싸면 고른다. 막혔으면 이 방향(up)으로 얼마나 가야 벗어나는지, 더 가도 비싸기만 하면 INF를 돌려준다.
	func _try(at: Vector2, price: float, gap: float, limit: float, up: bool) -> float:
		var below: float = at.y + size.y - head_bottom
		price += maxf(0.0, below) * BELOW
		if price >= minf(cost, limit):
			return INF if up or below > 0.0 else 0.0
		# 떠오르지 않아도 막힌 자리면 더 볼 것이 없다. 글자 줄에는 위아래로 빈 줄이 있어 세로 여백은 1px이면 된다.
		var still: Rect2 = Rect2(at, size).grow_individual(CombatPopup.PADDING, 1.0, CombatPopup.PADDING, 1.0)
		var way: float = _way_out(still, up)
		if way > 0.0:
			return way
		for head: Rect2 in rivals:
			if _gap(Rect2(at, size), head) <= gap:
				price += MISTAKEN
				break
		var starred: bool = star == Vector2.ZERO or not _covers_body(Rect2(at + (size - star) / 2.0, star).grow(1.0))
		# 위로 뜨는 전체 경로를 예약한다.
		for share: float in [1.0, 0.5, 0.0]:
			var area: Rect2 = still.grow_side(SIDE_TOP, FEEDBACK_RISE * share)
			var total: float = price + (1.0 - share) * STILL + (OTHER_BAR if _hits(bars, area) else 0.0)
			if total >= minf(cost if starred else bare_cost, limit) or (share > 0.0 and _way_out(area, true) > 0.0):
				continue
			if starred:
				spot = at
				rise = FEEDBACK_RISE * share
				cost = total
			else:
				bare_spot = at
				bare_rise = FEEDBACK_RISE * share
				bare_cost = total
			break
		return 0.0

	## area가 비었으면 0, 막혔으면 막은 것에서 위(up)나 아래로 벗어나는 거리.
	func _way_out(area: Rect2, up: bool) -> float:
		if area.position.x < view.position.x or area.end.x > view.end.x:
			return INF
		if area.position.y < view.position.y:
			return INF if up else view.position.y - area.position.y
		if area.end.y > view.end.y:
			return area.end.y - view.end.y if up else INF
		for rect: Rect2 in blocked:
			if rect.intersects(area):
				return area.end.y - rect.position.y if up else rect.end.y - area.position.y
		for shape: CombatUnit.ArtShape in shapes:
			var way: float = shape.way_out(area, up)
			if way > 0.0:
				return way
		return 0.0

	func _hits(rects: Array[Rect2], area: Rect2) -> bool:
		for rect: Rect2 in rects:
			if rect.intersects(area):
				return true
		return false

	func _covers_body(area: Rect2) -> bool:
		for shape: CombatUnit.ArtShape in shapes:
			if shape.way_out(area, true) > 0.0:
				return true
		return false


func _is_low(unit: CombatUnit) -> bool:
	return unit.hit_points <= floori(unit.get_max_hit_points() * LOW_HIT_POINT_RATIO)


static func reaction_texture(kind: String) -> Texture2D:
	if not _reaction_textures.has(kind):
		_reaction_textures[kind] = load("%s%s.png" % [REACTION_ICON_DIR, kind]) as Texture2D
	return _reaction_textures[kind]


## unit 위에 지금 떠 있는 반응 아이콘 종류. 없으면 빈 문자열이다.
func reaction_kind(unit: CombatUnit) -> String:
	for icon: Sprite2D in reaction_icons():
		if icon.get_meta("reaction_unit") == unit.get_instance_id():
			return str(icon.get_meta("reaction_kind"))
	return ""


func reaction_icons() -> Array[Sprite2D]:
	var icons: Array[Sprite2D] = []
	for child: Node in get_children():
		if child is Sprite2D and child.has_meta("reaction_unit"):
			icons.append(child as Sprite2D)
	return icons


## 유닛 머리 위 오른쪽에 반응 아이콘(REACTION_ICONS)을 잠깐 띄운다(#1043). 한 유닛에는 하나만 두고 새것으로 바꾼다.
## 이어하기 재실행과 적 턴 빠르게 보기(Engine.time_scale > 1)에서는 띄우지 않는다.
func show_reaction(unit: CombatUnit, kind: String) -> void:
	if _is_muted() or Engine.time_scale > 1.0 or not is_instance_valid(unit):
		return
	for old: Sprite2D in reaction_icons():
		if old.get_meta("reaction_unit") == unit.get_instance_id():
			old.free()
	var icon: Sprite2D = Sprite2D.new()
	icon.name = "Reaction"
	icon.texture = reaction_texture(kind)
	icon.centered = false
	icon.material = CombatHitEffects.PIXEL_ART
	icon.z_index = 9
	icon.set_meta("reaction_unit", unit.get_instance_id())
	icon.set_meta("reaction_kind", kind)
	add_child(icon)
	var size: Vector2 = icon.texture.get_size() * 0.5
	var gap: float = REACTION_BAR_GAP_Y if unit.get_status_icons().is_empty() else REACTION_STATUS_GAP_Y
	var corner: Vector2 = to_local(unit.to_global(
		Vector2(REACTION_ANCHOR_X, unit.floor_offset_y + unit.get_status_label_y() - gap)))
	var rest: Vector2 = (corner - Vector2(0, size.y)).round()
	# 꼬리 끝(왼쪽 아래)을 기준으로 작게 시작해 커지고, 살짝 떠오른 뒤 사라진다.
	icon.scale = Vector2.ONE * 0.25
	icon.position = corner - Vector2(0, size.y * 0.5)
	# 실제 시간으로 흐르게 해서 마지막 일격 슬로모션 중에도 1초 안에 사라진다.
	var tween: Tween = icon.create_tween().set_ignore_time_scale(true)
	tween.tween_property(icon, "scale", Vector2.ONE * 0.5, duration(REACTION_POP_TIME))
	tween.parallel().tween_property(icon, "position", rest, duration(REACTION_POP_TIME))
	tween.tween_property(icon, "position", rest - Vector2(0, REACTION_RISE),
		duration(REACTION_TIME - REACTION_POP_TIME - REACTION_FADE_TIME))
	tween.tween_property(icon, "modulate:a", 0.0, duration(REACTION_FADE_TIME))
	tween.tween_callback(icon.queue_free)
	icon.set_meta("reaction_tween", tween)
