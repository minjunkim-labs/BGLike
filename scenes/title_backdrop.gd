class_name TitleBackdrop
extends Node2D
## 타이틀 배경: 밤의 모닥불가에 전사·궁수·마법사가 모인 장면. 유닛·나무는 전투와 같은 도트를 쓰고,
## 하늘·산·땅·천막·불은 `scenes/ui/art/sources/draw_title_scene.py`가 그린 그림이다.
## 좌표는 모두 장면 텍셀이다. 장면을 2배로 키워 1텍셀이 2 논리 px다(docs/design/pixel-art.md UI 절).
## 움직임은 모두 `clock` 하나를 따르는 장식이고 입력을 받지 않는다.

const SCENE_SCALE: float = 2.0
## 그림이 덮는 범위. 하늘 그림 위쪽(음수 y)은 하늘의 맨 위 색 한 가지로 잇는다.
const AREA: Rect2 = Rect2(0, -80, 640, 372)
## 화면 가운데에 놓는 장면의 점. 16:9 화면에는 가로 160~480, 세로 18~198이 보인다.
const CENTER: Vector2 = Vector2(320, 108)
const GROUND_TOP: float = 118.0
const FIRE: Vector2 = Vector2(372, 158)
const MOON: Vector2 = Vector2(430, 38)
const ART: String = "res://scenes/ui/art/title/%s.png"
const UNIT_FRAME: String = "res://scenes/combat/art/units/%s/idle/%s/%03d.png"
const TREE: Texture2D = preload("res://scenes/combat/art/props/tree.png")
const PIXEL_ART: Material = preload("res://scenes/combat/art/pixel_art.tres")
const LIT: Shader = preload("res://scenes/title_lit.gdshader")
## 영웅: [유닛 id, 보는 쪽, 발밑 위치, 불빛 세기]. 마법사는 외투가 밝아 빛을 덜 받아야 명암이 남는다.
const HEROES: Array = [["mage", "left", Vector2(402, 139), 0.86], ["warrior", "right", Vector2(320, 162), 1.0], ["archer", "left", Vector2(438, 168), 1.0]]
const TREES: Array[Vector2] = [Vector2(488, 132), Vector2(566, 150), Vector2(96, 146)]
const IDLE_FPS: float = 3.0
const FLAME_FRAMES: int = 12
const FLAME_FPS: float = 14.0
const CLOUD_SPEED: float = 1.6
const SHADOW: Color = Color(0.03, 0.035, 0.05, 0.45)
const SPARKS: int = 16
## 팔레트의 회청색을 밤하늘의 남색으로 기울인다.
const SKY_TINT: Color = Color(0.72, 0.88, 1.26)
const LAND_TINT: Color = Color(0.70, 0.83, 1.02)
const PIT_TINT: Color = Color(1.0, 0.86, 0.72)
const GLOW_COLOR: Color = Color(1.0, 0.55, 0.20)

var heroes: Array[AnimatedSprite2D] = []
## 장면이 시작된 뒤의 시간(초). 모든 움직임이 이 값만 따른다.
var clock: float = 0.0

var _beat: float = -1.0
var _clouds: Sprite2D
var _flame: Sprite2D
var _stars: Node2D
var _sparks: Node2D
var _glows: Array[Sprite2D] = []
var _lit: Array[ShaderMaterial] = []


func _ready() -> void:
	scale = Vector2.ONE * SCENE_SCALE
	_drawn(func(node: Node2D) -> void: node.draw_rect(Rect2(AREA.position, Vector2(AREA.size.x, -AREA.position.y)),
		Color("0d0f14") * SKY_TINT))
	_picture("sky", Vector2.ZERO).modulate = SKY_TINT
	_stars = _drawn(_draw_stars)
	_picture("moon", MOON - Vector2(15, 15))
	_glow(MOON, 46, Color(0.62, 0.72, 1.0, 0.26), false)
	_clouds = _picture("clouds", Vector2.ZERO)
	_clouds.region_enabled = true
	_clouds.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	_clouds.modulate = SKY_TINT
	_picture("land", Vector2.ZERO).modulate = LAND_TINT
	var ground: Sprite2D = _picture("ground", Vector2(0, GROUND_TOP))
	ground.material = _lit_material(Vector2(0, GROUND_TOP) - FIRE, 0.0, 150.0, true)
	_glow(FIRE + Vector2(0, -4), 92, Color(GLOW_COLOR, 0.30), true, 0.55)
	for foot: Vector2 in TREES:
		_prop(TREE, foot, Vector2(32, 88), 0.55)
	_prop(load(ART % "tent") as Texture2D, Vector2(486, 157), Vector2(50, 66), 0.6)
	# 불빛 번짐은 영웅보다 뒤에 둔다. 앞에 두면 가까운 마법사의 옷 명암이 노랗게 덮인다.
	_glow(FIRE + Vector2(0, -20), 62, Color(GLOW_COLOR, 0.46), true)
	for hero: Array in HEROES:
		_add_hero(hero[0], hero[1], hero[2], hero[3])
		if hero[0] == "mage":
			_add_fire()
	_drawn(func(node: Node2D) -> void: _draw_shadow(node, Vector2(304, 184)))
	_prop(load(ART % "log") as Texture2D, Vector2(306, 184), Vector2(26, 19), 0.9)
	_shade()
	_sparks = _drawn(_draw_sparks)
	get_viewport().size_changed.connect(_center)
	_center()
	_show_clock()


func _process(delta: float) -> void:
	clock += delta
	_show_clock()


## 장면의 CENTER를 화면 가운데에 둔다. 정수 논리 px에 맞춘다.
func _center() -> void:
	position = (get_viewport_rect().size / 2.0 - CENTER * SCENE_SCALE).round()


func _show_clock() -> void:
	_flame.frame = int(clock * FLAME_FPS) % FLAME_FRAMES
	# 전투 유닛처럼 엇박으로 숨 쉰다(#1042). 그림 한 장 시간의 1/3씩 어긋나 셋이 같은 순간에 바뀌지 않는다.
	for index: int in range(heroes.size()):
		heroes[index].frame = int(clock * IDLE_FPS + index / 3.0) % heroes[index].sprite_frames.get_frame_count("default")
	_clouds.region_rect = Rect2(floorf(-clock * CLOUD_SPEED), 0, AREA.size.x, _clouds.texture.get_height())
	_sparks.queue_redraw()
	# 불빛과 별은 도트처럼 초당 12번만 바뀐다.
	var beat: float = floorf(clock * 12.0) / 12.0
	if beat == _beat:
		return
	_beat = beat
	var energy: float = 1.0 + 0.03 * sin(beat * 4.1) + 0.02 * sin(beat * 7.3 + 1.0) + 0.01 * sin(beat * 13.0)
	for lit: ShaderMaterial in _lit:
		lit.set_shader_parameter("energy", energy)
	for glow: Sprite2D in _glows:
		glow.self_modulate.a = 1.0 + (energy - 1.0) * 3.0
	_stars.queue_redraw()


func _picture(id: String, at: Vector2) -> Sprite2D:
	var sprite: Sprite2D = Sprite2D.new()
	sprite.name = id.capitalize()
	sprite.texture = load(ART % id) as Texture2D
	sprite.centered = false
	sprite.position = at
	sprite.material = PIXEL_ART
	add_child(sprite)
	return sprite


func _prop(texture: Texture2D, foot: Vector2, pivot: Vector2, rim: float) -> void:
	var sprite: Sprite2D = Sprite2D.new()
	sprite.texture = texture
	sprite.centered = false
	sprite.offset = -pivot
	sprite.position = foot
	sprite.material = _lit_material(foot - FIRE, signf(FIRE.x - foot.x), 150.0, false, rim)
	add_child(sprite)


func _add_hero(id: String, direction: String, foot: Vector2, strength: float) -> void:
	var shadow: Node2D = _drawn(func(node: Node2D) -> void: _draw_shadow(node, foot))
	shadow.name = id.capitalize() + "Shadow"
	var frames: SpriteFrames = SpriteFrames.new()
	for index: int in range(2):
		frames.add_frame("default", load(UNIT_FRAME % [id, direction, index]) as Texture2D)
	var sprite: AnimatedSprite2D = AnimatedSprite2D.new()
	sprite.name = id.capitalize()
	sprite.sprite_frames = frames
	sprite.centered = false
	sprite.offset = Vector2(-32, -56)
	sprite.position = foot
	sprite.material = _lit_material(foot - FIRE, signf(FIRE.x - foot.x), 260.0, false, strength, strength)
	add_child(sprite)
	heroes.append(sprite)


func _add_fire() -> void:
	_picture("pit_back", FIRE - Vector2(24, 15)).modulate = PIT_TINT
	_flame = _picture("flame", FIRE - Vector2(20, 49))
	_flame.hframes = FLAME_FRAMES
	_picture("pit_front", FIRE - Vector2(24, 15)).modulate = PIT_TINT


func _lit_material(from_fire: Vector2, side: float, reach: float, is_ground: bool, rim: float = 0.85,
		strength: float = 1.0) -> ShaderMaterial:
	var result: ShaderMaterial = ShaderMaterial.new()
	result.shader = LIT
	result.set_shader_parameter("from_fire", from_fire)
	result.set_shader_parameter("side", side)
	result.set_shader_parameter("reach", reach)
	result.set_shader_parameter("is_ground", is_ground)
	result.set_shader_parameter("rim", rim)
	result.set_shader_parameter("strength", strength)
	_lit.append(result)
	return result


## 부드러운 가산 빛(#1045에서 고른 효과 화풍). 불빛이면 깜빡인다.
func _glow(at: Vector2, radius: float, color: Color, flickers: bool, squash: float = 1.0) -> void:
	var gradient: Gradient = Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.35, 0.7, 1.0])
	gradient.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0.45), Color(1, 1, 1, 0.12), Color(1, 1, 1, 0)])
	var texture: GradientTexture2D = GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	texture.width = 128
	texture.height = 128
	var sprite: Sprite2D = Sprite2D.new()
	sprite.texture = texture
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	sprite.position = at
	sprite.scale = Vector2(1.0, squash) * radius / 64.0
	sprite.modulate = color
	var additive: CanvasItemMaterial = CanvasItemMaterial.new()
	additive.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	sprite.material = additive
	add_child(sprite)
	if flickers:
		_glows.append(sprite)


## 메뉴가 놓이는 왼쪽을 바깥 색으로 가라앉힌다.
func _shade() -> void:
	var gradient: Gradient = Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.30, 0.48])
	gradient.colors = PackedColorArray([Color("0d0f14cc"), Color("0d0f1499"), Color("0d0f1400")])
	var texture: GradientTexture2D = GradientTexture2D.new()
	texture.gradient = gradient
	texture.width = int(AREA.size.x)
	texture.height = 1
	var sprite: Sprite2D = Sprite2D.new()
	sprite.texture = texture
	sprite.centered = false
	sprite.position = AREA.position
	sprite.scale = Vector2(1, AREA.size.y)
	add_child(sprite)


func _drawn(painter: Callable) -> Node2D:
	var node: Node2D = Node2D.new()
	node.draw.connect(painter.bind(node))
	add_child(node)
	return node


## 발밑 그림자. 불 반대쪽으로 늘어난다.
func _draw_shadow(node: Node2D, foot: Vector2) -> void:
	var away: float = signf(foot.x - FIRE.x)
	for row: int in range(-4, 5):
		var half: float = roundf(19.0 * sqrt(1.0 - pow(row / 4.4, 2.0)))
		node.draw_rect(Rect2(foot.x + away * 8.0 - half, foot.y - 2 + row, half * 2.0, 1), SHADOW)


func _draw_stars(node: Node2D) -> void:
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	random.seed = 77
	for index: int in range(150):
		var at: Vector2 = Vector2(random.randi_range(0, 639), random.randi_range(0, 78))
		var phase: float = random.randf() * TAU
		var speed: float = random.randf_range(0.6, 1.8)
		var big: bool = random.randf() < 0.1
		if at.distance_to(MOON) < 24.0:
			continue
		var level: float = 0.35 + 0.4 * floorf(1.5 + 1.5 * sin(clock * speed + phase)) / 3.0
		var color: Color = Color(Color("f2e9d8") if big else Color("b4bcc8"), level * (1.0 - at.y / 110.0))
		node.draw_rect(Rect2(at, Vector2.ONE), color)
		if big:
			for step: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
				node.draw_rect(Rect2(at + step, Vector2.ONE), Color(color, color.a * 0.4))


## 불티. 시간만으로 자리를 정해서 저장할 상태가 없다.
func _draw_sparks(node: Node2D) -> void:
	for index: int in range(SPARKS):
		var life: float = 1.8 + fmod(index * 0.37, 1.4)
		var turn: float = clock / life + index * 0.618
		var age: float = fmod(turn, 1.0)
		var lane: float = fmod(floorf(turn) * 0.754 + index * 0.433, 1.0) - 0.5
		var x: float = FIRE.x + lane * 18.0 + sin(age * 7.0 + index) * (2.0 + age * 7.0) + age * 10.0
		var y: float = FIRE.y - 14.0 - age * (62.0 + 30.0 * absf(lane))
		var color: Color = Color("ffe59a") if age < 0.3 else Color("e5a952") if age < 0.65 else Color("be5a64")
		node.draw_rect(Rect2(floorf(x), floorf(y), 1, 1), Color(color, 1.0 - smoothstep(0.7, 1.0, age)))
