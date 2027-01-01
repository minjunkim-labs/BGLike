class_name CombatHitEffects
extends Node2D
## 타격 섬광·히트스톱·빗나감 잔상(#559) 및 스킬·상태·전투 불능 효과(#634~#636). 표시만 하고 전투 진행은 기다리지 않는다.
## 모든 시간은 전체 속도 계수(CombatPresentation.PRESENTATION_SPEED)와 게임 시간(Engine.time_scale)을 따른다.

const HITSTOP_TIME: float = 0.05
const RECOIL_DISTANCE: float = 2.0
const RECOIL_TIME: float = 0.04
const AFTERIMAGE_OFFSET: float = 3.0
const AFTERIMAGE_TIME: float = 0.25
const AFTERIMAGE_COLOR: Color = Color(0.6, 0.75, 1.0, 0.55)
## 타격 섬광(#559)과 스킬 효과(#634·#705): 폴더별 프레임 수. 그림은 draw_hit_effects.py·draw_skill_effects.py·draw_mage_effects.py가 찍는다.
const SKILL_FRAME_COUNTS: Dictionary = {"hit_flash": 6, "shield": 8, "heal": 8, "buff": 8, "sweep_front": 6, "sweep_back": 6,
	"sweep_wide_front": 6, "sweep_wide_back": 6,
	"keystone": 8}
## 상태 이상 효과(#635): 폴더별 프레임 수. 그림은 draw_status_effects.py가 찍는다. 재생 규칙은 스킬 효과와 같다.
const STATUS_FRAME_COUNTS: Dictionary = {"stun": 8, "burn": 8, "poison": 8, "fallen": 8, "ignite": 8}
## 전투 불능 효과(#636): 폴더별 프레임 수. 그림은 draw_down_effect.py가 찍는다. 유닛 자신의 연출이라 전체 속도 계수(#516)를 곱한다.
const DOWN_FRAME_COUNTS: Dictionary = {"down": 8}
## 착지 먼지와 상자·바위 파편(#1047): 폴더별 프레임 수. 그림은 draw_impact_effects.py가, 바위벽의 두 효과(#705)는 draw_rock_wall_effects.py가,
## 지각 해일의 두 효과(#1226)는 draw_crust_wave_effect.py가 찍는다.
const IMPACT_FRAME_COUNTS: Dictionary = {"land": 8, "wood_chip": 8, "wood_break": 8, "stone_chip": 8, "stone_break": 8,
	"wall_rise": 8, "wall_break": 8, "crust_wave": 8, "crust_wave_back": 8}
## 지각 해일의 물결이 한 칸을 지나는 프레임 수.
const CRUST_WAVE_CELL_FRAMES: float = 4.0
## 파편 그림 안에서 칸 표면 기준점(그림 px). 파편은 표면 중앙에서 튀어 오른다(CombatMap.prop_impact).
const IMPACT_SURFACE_ANCHOR: Vector2 = Vector2(32, 48)
## #1045·#967: 효과는 유닛 그림(12fps)보다 빠른 프레임으로 돈다.
const EFFECT_FPS: float = 24.0
## #1045·#967: 효과 위에 더하는(가산) 부드러운 빛 층. 폴더 `<효과>_glow`, 프레임 수는 효과와 같다.
const GLOW_EFFECTS: Array[String] = ["burn", "poison", "ignite", "hit_flash", "shield", "heal", "buff", "sweep_front", "sweep_back",
	"sweep_wide_front", "sweep_wide_back"]
## #1045: 먼지 효과는 재생 후반에 반투명으로 옅어진다. 시작 비율과 끝 알파.
const DUST_EFFECTS: Array[String] = ["fallen", "down", "land"]
const DUST_FADE_START: float = 0.5
const DUST_FADE_ALPHA: float = 0.3
const DOWN_FADE_TIME: float = 0.35
const DOWN_SINK: float = 4.0
const DOWN_FLASH_COLOR: Color = Color(2.0, 2.0, 2.0, 1.0)
const DOWN_FLASH_TIME: float = 0.06
## 화면 흔들림 세기(정수 논리 px, #982). 시간·모양은 `CombatCamera.SHAKE_PATTERN`이다.
const SHAKE_CRITICAL: int = 2
const SHAKE_DOWN: int = 2
const SHAKE_SWEEP: int = 1
const SKILL_FRAME_PATH: String = "res://scenes/combat/art/effects/%s/%03d.png"


## 전투 불능(사라짐) 애니메이션의 전체 게임 시간(초, #728). 잔상 번쩍임 뒤 가라앉는 페이드와 down 폭발 중 긴 쪽이다.
static func down_duration() -> float:
	var ghost_time: float = DOWN_FLASH_TIME + CombatPresentation.duration(DOWN_FADE_TIME)
	var burst_time: float = float(DOWN_FRAME_COUNTS["down"]) / CombatPresentation.fps(EFFECT_FPS)
	return maxf(ghost_time, burst_time)


## 땅에 까는 효과 그림에서 칸 윗면 중심에 놓는 점과 캔버스 중심(그림 px). 몸에 붙는 효과와 잔상은 유닛 그림과
## 겹쳐 그렸으므로 유닛 그림의 기준점(CombatUnit.SPRITE_PIVOT)을 쓴다.
const UNIT_EFFECT_ANCHOR: Vector2 = Vector2(32, 56)
## 효과·잔상 그림은 유닛 프레임과 같은 0.5배로 그린다.
const EFFECT_SCALE: float = 0.5
const UNIT_EFFECT_CENTER: Vector2 = Vector2(32, 32)
## 곡사 투사체가 가장 높이 오르는 높이(화면 px).
const LOB_HEIGHT: float = 24.0
const SWEEP_CENTER: Vector2 = Vector2(64, 32)
const SWEEP_FRONT_ANCHOR: Vector2 = Vector2(64, 26)
const SWEEP_BACK_ANCHOR: Vector2 = Vector2(64, 37)
## 큰 궤적의 그림이 보통 궤적보다 큰 배율.
const SWEEP_WIDE_SCALE: float = 2.25
const PIXEL_ART: Material = preload("res://scenes/combat/art/pixel_art.tres")

static var _skill_frames: Dictionary = {}
var _glow_material: CanvasItemMaterial


## at 자리에 섬광을 한 번 재생한다. target이 유닛이면 히트스톱과 밀림도 한다(상자는 null).
func play_hit(attacker: CombatUnit, target: CombatUnit, at: Vector2) -> void:
	_spawn("hit_flash", at, false)
	if target != null:
		_hitstop(attacker, target)


## 지금 화면 카메라를 strength 논리 px로 흔든다. 전투 카메라가 아니면(테스트 등) 아무것도 하지 않는다.
func shake(strength: int) -> void:
	var camera: CombatCamera = get_viewport().get_camera_2d() as CombatCamera
	if camera != null:
		camera.shake(strength)


func play_miss(attacker: CombatUnit, target: CombatUnit) -> void:
	play_afterimage(target, away(attacker, target) * AFTERIMAGE_OFFSET)


## 유닛이 지금 보이는 자리에서 shift(논리 px)만큼 옆에 푸른 잔상을 남기고 흐려지게 한다.
func play_afterimage(target: CombatUnit, shift: float = 0.0) -> void:
	var ghost: Sprite2D = Sprite2D.new()
	ghost.texture = target.current_frame_texture()
	ghost.material = target.art_material()
	ghost.centered = false
	ghost.offset = -CombatUnit.SPRITE_PIVOT
	ghost.scale = Vector2.ONE * EFFECT_SCALE
	ghost.modulate = AFTERIMAGE_COLOR
	ghost.position = target.position + Vector2(shift, target.floor_offset_y + target.body_offset_y)
	add_child(ghost)
	var tween: Tween = ghost.create_tween()
	tween.tween_property(ghost, "modulate:a", 0.0, CombatPresentation.duration(AFTERIMAGE_TIME))
	tween.tween_callback(ghost.queue_free)


## 성스러운 장막의 방어막. 표시만 하고 기다리지 않는다.
func play_shield(unit: CombatUnit) -> void:
	_play_on_unit("shield", unit)


## 숨 고르기·물약의 회복.
func play_heal(unit: CombatUnit) -> void:
	_play_on_unit("heal", unit)


## 전투의 함성을 받은 아군 하나.
func play_buff(unit: CombatUnit) -> void:
	_play_on_unit("buff", unit)


## 휩쓸기 궤적. 시전자의 발끝을 기준으로 놓는다. direction은 시전자에서 고른 정면 칸으로 가는 화면 방향이다. 아래쪽이면 앞, 위쪽이면 뒤 그림이고 왼쪽이면 뒤집는다.
## around(강화)면 등 뒤까지 한 바퀴 벤다. wide(절대성공)면 거리 2까지 닿는 큰 궤적이 정면을 맡는다.
func play_sweep(actor: CombatUnit, direction: Vector2, around: bool = false, wide: bool = false) -> void:
	_spawn_trail(actor, direction, wide)
	if around:
		_spawn_trail(actor, -direction, false)


func _spawn_trail(actor: CombatUnit, direction: Vector2, wide: bool) -> void:
	var front: bool = direction.y >= 0.0
	var anchor: Vector2 = (SWEEP_FRONT_ANCHOR if front else SWEEP_BACK_ANCHOR) - SWEEP_CENTER
	_spawn(("sweep_wide_" if wide else "sweep_") + ("front" if front else "back"),
		_unit_anchor(actor) + CombatUnit.frame_offset(UNIT_EFFECT_ANCHOR) - anchor * (SWEEP_WIDE_SCALE if wide else 1.0) * EFFECT_SCALE,
		direction.x < 0.0)


## 곡사가 progress(0~1)에서 지나는 자리.
static func lob_point(from: Vector2, to: Vector2, progress: float) -> Vector2:
	return from.lerp(to, progress) - Vector2(0.0, LOB_HEIGHT * 4.0 * progress * (1.0 - progress))


## 곡사 투사체(쐐기돌). from에서 to까지 포물선으로 날아가고 끝나면 사라진다. 비행이 끝날 때까지 기다린다.
func lob(from: Vector2, to: Vector2, folder: String, flight: float) -> void:
	var sprite: AnimatedSprite2D = AnimatedSprite2D.new()
	sprite.sprite_frames = effect_frames(folder)
	sprite.material = PIXEL_ART
	sprite.scale = Vector2.ONE * EFFECT_SCALE
	sprite.position = from
	add_child(sprite)
	sprite.play(&"play")
	var tween: Tween = create_tween()
	tween.tween_method(func(progress: float) -> void:
		sprite.position = lob_point(from, to, progress),
		0.0, 1.0, flight)
	await tween.finished
	sprite.queue_free()


## 기절·화상·독·넘어짐이 걸렸거나 화상·독 틱이 났을 때. kind는 효과 폴더 이름과 같다.
## at은 대상이 지금 선 칸의 표면이다. 밀려난 직후에는 unit.position이 아직 떠난 칸에 있어서 칸으로 놓는다.
func play_status(at: Vector2, kind: String) -> void:
	if STATUS_FRAME_COUNTS.has(kind) and kind != "ignite":
		_spawn(kind, at + (UNIT_EFFECT_CENTER - CombatUnit.SPRITE_PIVOT) * EFFECT_SCALE, false)


## 기름이 탄 칸 하나의 불기둥. at은 칸 표면이다.
func play_ignite(at: Vector2) -> void:
	_spawn("ignite", at + (UNIT_EFFECT_CENTER - UNIT_EFFECT_ANCHOR) * EFFECT_SCALE, false)


## 모래갑옷: 흩어진 돌 조각이 몸으로 모여든다. 바위 파편 그림을 거꾸로 재생한다.
func play_stone_armor(unit: CombatUnit) -> void:
	var stones: AnimatedSprite2D = AnimatedSprite2D.new()
	stones.sprite_frames = effect_frames("stone_break")
	stones.material = PIXEL_ART
	stones.scale = Vector2.ONE * EFFECT_SCALE
	stones.position = _unit_anchor(unit) + (UNIT_EFFECT_CENTER - CombatUnit.SPRITE_PIVOT) * EFFECT_SCALE
	add_child(stones)
	stones.animation_finished.connect(stones.queue_free)
	stones.play_backwards(&"play")


## 지각 해일의 물결이 한 칸을 지나는 게임 시간(초).
static func crust_wave_step_time() -> float:
	return CRUST_WAVE_CELL_FRAMES / CombatPresentation.fps(EFFECT_FPS)


## 점프 착지 먼지(#1047). at은 착지한 칸의 표면이다.
func play_land(at: Vector2) -> void:
	_spawn("land", at + (UNIT_EFFECT_CENTER - UNIT_EFFECT_ANCHOR) * EFFECT_SCALE, false)


## 전투 불능. leave_ghost로 세워 둔 잔상이 at까지 slide초 동안 미끄러지고, 번쩍인 뒤 가라앉으며 사라진다. 발치에서 down 폭발이 한 번 재생된다.
## 잔상은 유닛과 따로 서므로 유닛이 해제돼도 혼자 끝난다. at은 대상이 지금 선 칸의 표면이다.
func play_down(ghost: Sprite2D, at: Vector2, slide: float) -> void:
	var tween: Tween = ghost.create_tween()
	if slide > 0.0:
		tween.tween_property(ghost, "position", at, slide)
		tween.tween_property(ghost, "modulate", DOWN_FLASH_COLOR, 0.0)
	else:
		ghost.modulate = DOWN_FLASH_COLOR
	tween.tween_property(ghost, "modulate", Color.WHITE, DOWN_FLASH_TIME)
	tween.tween_property(ghost, "position:y", at.y + DOWN_SINK, CombatPresentation.duration(DOWN_FADE_TIME))
	tween.parallel().tween_property(ghost, "modulate:a", 0.0, CombatPresentation.duration(DOWN_FADE_TIME))
	tween.tween_callback(ghost.queue_free)
	_spawn("down", at + (UNIT_EFFECT_CENTER - UNIT_EFFECT_ANCHOR) * EFFECT_SCALE, false)


## 쓰러져 사라질 유닛 대신 그 자리에 세워 두는 그림. play_down이 쓰러뜨리고 지운다.
## downed 신호 때 불러야 한다(유닛이 숨기 전). 밀림·낙하·낙사는 칸만 바꾸고 downed를 내서 unit.position이 아직 떠난 칸에 있다(#717).
func leave_ghost(unit: CombatUnit, from: Vector2) -> Sprite2D:
	var ghost: Sprite2D = Sprite2D.new()
	ghost.texture = unit.current_frame_texture()
	ghost.material = unit.art_material()
	ghost.centered = false
	ghost.offset = -CombatUnit.SPRITE_PIVOT
	ghost.scale = Vector2.ONE * EFFECT_SCALE
	ghost.position = from
	add_child(ghost)
	return ghost


func _play_on_unit(folder: String, unit: CombatUnit) -> void:
	_spawn(folder, _unit_anchor(unit) + (UNIT_EFFECT_CENTER - CombatUnit.SPRITE_PIVOT) * EFFECT_SCALE, false)


func _unit_anchor(unit: CombatUnit) -> Vector2:
	return unit.position + Vector2(0, unit.floor_offset_y + unit.body_offset_y)


func _spawn(folder: String, at: Vector2, flip: bool) -> void:
	var sprite: AnimatedSprite2D = AnimatedSprite2D.new()
	sprite.sprite_frames = effect_frames(folder)
	sprite.material = PIXEL_ART
	sprite.scale = Vector2.ONE * EFFECT_SCALE
	sprite.position = at
	sprite.flip_h = flip
	add_child(sprite)
	sprite.animation_finished.connect(sprite.queue_free)
	# 빛 층은 효과 그림의 자식이라 같은 자리·크기·뒤집기를 따르고 함께 사라진다.
	if folder in GLOW_EFFECTS:
		var glow: AnimatedSprite2D = AnimatedSprite2D.new()
		glow.name = "Glow"
		glow.sprite_frames = effect_frames(folder + "_glow")
		glow.material = _additive()
		glow.flip_h = flip
		sprite.add_child(glow)
		glow.play(&"play")
	if folder in DUST_EFFECTS:
		var length: float = float(sprite.sprite_frames.get_frame_count(&"play")) / sprite.sprite_frames.get_animation_speed(&"play")
		var tween: Tween = sprite.create_tween()
		tween.tween_interval(length * DUST_FADE_START)
		tween.tween_property(sprite, "modulate:a", DUST_FADE_ALPHA, length * (1.0 - DUST_FADE_START))
	sprite.play(&"play")


func _additive() -> CanvasItemMaterial:
	if _glow_material == null:
		_glow_material = CanvasItemMaterial.new()
		_glow_material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	return _glow_material


## 효과 폴더의 재생용 프레임. 맵의 파편(#1047)도 같은 캐시를 쓴다.
static func effect_frames(folder: String) -> SpriteFrames:
	if not _skill_frames.has(folder):
		var frames: SpriteFrames = SpriteFrames.new()
		frames.remove_animation("default")
		frames.add_animation(&"play")
		var base: String = folder.trim_suffix("_glow")
		frames.set_animation_speed(&"play", CombatPresentation.fps(EFFECT_FPS))
		frames.set_animation_loop(&"play", false)
		var count: int = (DOWN_FRAME_COUNTS[base] if DOWN_FRAME_COUNTS.has(base)
				else IMPACT_FRAME_COUNTS[base] if IMPACT_FRAME_COUNTS.has(base)
				else SKILL_FRAME_COUNTS[base] if SKILL_FRAME_COUNTS.has(base) else STATUS_FRAME_COUNTS[base])
		for index: int in range(count):
			frames.add_frame(&"play", load(SKILL_FRAME_PATH % [folder, index]) as Texture2D)
		_skill_frames[folder] = frames
	return _skill_frames[folder]


## 공격자 반대쪽의 수평 방향(-1 또는 1).
static func away(attacker: CombatUnit, target: CombatUnit) -> float:
	if attacker == null or not is_instance_valid(attacker) or absf(target.position.x - attacker.position.x) < 0.5:
		return 1.0
	return signf(target.position.x - attacker.position.x)


func _hitstop(attacker: CombatUnit, target: CombatUnit) -> void:
	var direction: float = away(attacker, target)
	target.set_hit_pause(true)
	await get_tree().create_timer(CombatPresentation.duration(HITSTOP_TIME), false).timeout
	if not is_instance_valid(target):
		return
	target.set_hit_pause(false)
	var recoil_time: float = CombatPresentation.duration(RECOIL_TIME)
	var tween: Tween = create_tween()
	tween.tween_property(target, "recoil_offset", Vector2(direction * RECOIL_DISTANCE, 0), recoil_time)
	tween.tween_property(target, "recoil_offset", Vector2.ZERO, recoil_time)
	await tween.finished
	if is_instance_valid(target):
		target.recoil_offset = Vector2.ZERO
