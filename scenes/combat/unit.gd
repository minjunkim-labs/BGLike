class_name CombatUnit
extends Node2D
## 팀과 직업, 격자 위치와 유닛별 턴 자원·도트 애니메이션.

enum Kind { WARRIOR = 0, ARCHER = 1, SPIDERLING = 2, MOTHER_SPIDER = 3, SCRAP_ROBOT_1000 = 4, SCRAP_ROBOT_2000 = 5, SCRAP_ROBOT_3000 = 6, FOG_SPIDER = 7, MAGE = 8, STONE_FAIRY = 9 }
enum TurnResource { ACTION, BONUS_ACTION, REACTION }
enum Ability { STRENGTH, AGILITY, FINESSE, INTELLIGENCE, WILL, HEALTH }

## 능력치 기획서(docs/design/combat/ability.md) 6-1의 능력치 순서 상수. 수치는 CombatUnitDefinitions가 가진다.
## 아이템 `stats`의 능력치 가감 키. 순서는 Ability와 같다.
const ABILITY_MODIFIER_KEYS: Array[String] = ["strength_modifier", "agility_modifier", "finesse_modifier",
	"intelligence_modifier", "will_modifier", "health_modifier"]
## 능력치 6종의 영문 파일 식별자와 대표 색(docs/design/combat/ability.md 3-4, #795). 순서는 Ability와 같다.
const ABILITY_IDS: Array[String] = ["strength", "agility", "finesse", "intelligence", "will", "health"]
const ABILITY_COLORS: Array[Color] = [Color("be5a64"), Color("8f8d42"), Color("e5a952"),
	Color("6fb0a8"), Color("7270c8"), Color("9a72aa")]
## 어두운 패널(#161A22) 작은 글씨용 고대비 능력치 색(대비비 6.6 이상, #824).
const ABILITY_TEXT_COLORS: Array[Color] = [Color("ff8a80"), Color("6ee7b7"), Color("fde047"),
	Color("67e8f9"), Color("c4b5fd"), Color("f472b6")]
const ABILITY_ICON_DIR: String = "res://scenes/combat/art/icons/abilities/"
const STAT_ICON_DIR: String = "res://scenes/combat/art/icons/stats/"
const STAT_IDS: Array[String] = ["hp", "ac", "attack", "range", "movement"]
## 능력치 아이콘 표시 크기(48×48 원본의 0.25배 = 12 논리px, #795).
const ABILITY_ICON_SIZE: int = 12
static var ABILITY_NAMES: Array[String]:
	get:
		return _ability_names.value()
static var _ability_names: LocalizedValue = LocalizedValue.new(func() -> Array[String]:
	return [TranslationServer.tr("힘"), TranslationServer.tr("민첩"), TranslationServer.tr("솜씨"),
		TranslationServer.tr("지능"), TranslationServer.tr("의지"), TranslationServer.tr("건강")])
static var _ability_icons: Dictionary[int, Texture2D] = {}
static var _stat_icons: Dictionary[String, Texture2D] = {}
## 유닛 위 상태 아이콘(#963). 16×16 원본을 0.5배(8 논리px)로 HP 바 위에 STATUS_ICON_LIMIT칸까지 보이고, 넘치면 마지막 칸이 점 셋이다.
## 다음 행동을 고르는 데 필요한 것만 둔다: 움직이지 못함, 턴마다 피해, 명중 불리, 겨눌 수 없음, 막아 줌, 명중 이로움.
## 칸을 보면 아는 것(개미지옥, 물)과 특성, 쉬는 턴은 유닛 정보에만 둔다. 순서는 해로운 상태부터다. scripts/test_draw_status_icons.py가 생성 기록과 이 순서를 맞춘다.
const STATUS_ICON_DIR: String = "res://scenes/combat/art/icons/statuses/"
const POPUP_ICON_DIR: String = "res://scenes/combat/art/icons/popups/"
const STATUS_ICON_ORDER: Array[String] = ["stun", "fallen", "concentration", "overload", "burn", "poison", "distracted", "stealth", "shield", "stone_armor", "battle_cry"]
const STATUS_ICON_LIMIT: int = 3
const STATUS_ICON_SIZE: float = 8.0
## 상태가 새로 걸리면 그 아이콘이 STATUS_FLASH_LIFT만큼 떠서 빛나다가 제자리로 내려온다. 시간은 초.
const STATUS_FLASH_GLOW: Texture2D = preload("res://scenes/combat/art/icons/popups/status_glow.png")
const STATUS_FLASH_LIFT: float = 3.0
const STATUS_FLASH_HOLD: float = 0.32
const STATUS_FLASH_DROP: float = 0.12
const STATUS_FLASH_FADE: float = 0.25
## 중첩 수는 외곽선까지 찍은 도트 숫자로 그린다. 스킬 칸의 횟수와 같은 그림이다.
const STATUS_DIGITS: Font = preload("res://scenes/ui/art/frames/slot_digits.png")
const STATUS_DIGITS_SIZE: int = 8
## 더 걸린 상태가 있다는 점 셋. 수를 적으면 능력치가 오른 것처럼 읽혀, 몇 개인지는 유닛 정보에서 본다. 점의 한 변과 점 사이 간격은 논리 px이다.
const STATUS_MORE_DOT: float = 2.0
const STATUS_MORE_STEP: float = 3.0
const STATUS_MORE_WIDTH: float = STATUS_MORE_STEP * 2.0 + STATUS_MORE_DOT + 2.0
## 마지막 아이콘의 중첩 수가 점에 붙지 않게 띄우는 간격.
const STATUS_MORE_GAP: float = 3.0
## 도트 숫자 칸(높이 8)은 글자 기준선 아래로 4 논리px 내려온다.
const STATUS_DIGITS_DROP: float = 4.0
static var _status_icons: Dictionary[String, Texture2D] = {}
static var _portraits: Dictionary[String, Texture2D] = {}
## 얼굴 초상의 한 변(그림 px)과, 유닛마다 얼굴 칸의 왼쪽 위(오른쪽을 볼 때의 대기 그림 px). 눈이 칸 안에 들어오게 골랐다.
const FACE_SIDE: int = 30
const FACES: Dictionary[String, Vector2i] = {
	"warrior": Vector2i(17, 2),
	"archer": Vector2i(14, 1),
	"mage": Vector2i(14, 6),
	"stone_fairy": Vector2i(17, 15),
	"novice_barbarian": Vector2i(16, 3),
	"novice_archer": Vector2i(15, 4),
	"scrap_robot_1000": Vector2i(18, 15),
	"scrap_robot_2000": Vector2i(17, 3),
	"scrap_robot_3000": Vector2i(19, 1),
	"spiderling": Vector2i(17, 28),
	"mother_spider": Vector2i(23, 18),
	"fog_spider": Vector2i(21, 16),
}
static var _faces: Dictionary[String, Texture2D] = {}
static var _ability_mention: LocalizedValue = LocalizedValue.new(_build_ability_mention)

const MOVEMENT_PER_TURN: int = 6

## 주사위 실패 색과 적 위협 영역 색. 맵 위 편 표시는 TEAM_* 색을 쓴다.
const ENEMY_COLOR: Color = Color("df6256")
## 맵 위 HP 막대와 발밑 마름모의 편 색(#1003). 초상 띠와 같은 팔레트 색이다.
const TEAM_ALLY_COLOR: Color = Color("3b82f6")
const TEAM_ENEMY_COLOR: Color = Color("ef4444")
## 발밑 마름모. 칸 윗면(64×32)의 0.3배 크기이고 옅은 면 위에 1px 선을 그린다(#1003).
## 상수 배열에서 매번 새로 만들어 돌려주므로 부르는 쪽이 모양을 바꿀 수 없다.
const FOOT_DIAMOND_POINTS: Array[Vector2] = [Vector2(-9, 0), Vector2(0, -4), Vector2(9, 0), Vector2(0, 4)]
const FOOT_FILL_ALPHA: float = 0.35
## 아군 그림 재질. 바닥 대비를 맞추려고 밝힐 수 있다(#1003). 지금 lift는 0이라 원본 색 그대로다(#1014). 값은 재질 파일에 있다.
const ALLY_ART_MATERIAL: Material = preload("res://scenes/combat/art/ally_unit_art.tres")
const UNIT_ART_MATERIAL: Material = preload("res://scenes/combat/art/pixel_art.tres")
## 대기 동작의 기본 fps와 유닛마다 다르게 주는 속도 폭(#1042). 0.1이면 기본값의 90~110%다.
const IDLE_FPS: float = 3.0
const IDLE_FPS_SPREAD: float = 0.1
## 유닛 그림(64×64)에서 칸 윗면 중심에 놓는 점과 표시 배율. 가로 32는 두 발의 가운데다. 가장 낮은 발끝(그림 px 56)이
## 칸 중심보다 4 논리px 앞에 와서 두 발이 칸 중심을 감싼다. 소품의 발 위치(CombatMap.ART_FOOT_OFFSETS)와 같은 높이다.
const SPRITE_PIVOT: Vector2 = Vector2(32, 48)
const SPRITE_SCALE: float = 0.5
## 유닛 그림에서 맞는 자리로 쓰는 몸통 가운데(그림 px).
const BODY_POINT: Vector2 = Vector2(32, 28)
## 근접 동작을 하는 원거리 유닛의 자세(art/units/<id>/bash). 없는 유닛은 공격 그림을 쓴다.
const BASH_STATE: String = "bash"
## 여러 장으로 그린 기본 공격의 장별 기본 시간(초). 여기에 없는 유닛은 두 장(준비, 타격)을 CombatPresentation이 몸의 움직임과 함께 넘긴다.
## 전체 속도 0.7에서 전사는 준비 0.05, 치켜들기 0.071, 내려치기 0.05, 타격 0.1, 되돌리기 0.079+0.06초로 합계 0.41초다.
const SWING_FRAME_TIMES: Dictionary[String, Array] = {
	"warrior": [0.035, 0.05, 0.035, 0.07, 0.055, 0.042],
	"archer": [0.035, 0.05, 0.05, 0.07, 0.055, 0.042],
	"mage": [0.035, 0.05, 0.035, 0.07, 0.055, 0.042],
	# 적은 주사위를 보이지 않는다. 치켜든 도끼나 앞다리를 알아보도록 길게 들고, 두 장짜리 적과 같은 때에 닿는다.
	"novice_barbarian": [0.055, 0.1, 0.04, 0.08, 0.055, 0.042],
	"mother_spider": [0.055, 0.1, 0.04, 0.08, 0.055, 0.042],
}
## 여러 장 공격에서 자세를 다 잡은 장. 전사와 풋내기 야만인은 무기를 치켜들고, 궁수는 시위를 끝까지 당기고, 마법사는 지팡이를, 엄마 거미는 앞다리를 치켜든다.
const SWING_RAISED_FRAME: int = 1
## 두 장짜리 공격과 후려치기의 준비 장과 타격 장.
const SIMPLE_RAISED_FRAME: int = 0
const SIMPLE_STRIKE_FRAME: int = 1
## 칼·도끼·앞다리가 닿거나 화살·쐐기돌이 떠나는 장.
const SWING_STRIKE_FRAMES: Dictionary[String, int] = {"warrior": 3, "archer": 2, "mage": 3, "novice_barbarian": 3, "mother_spider": 3}
const PORTRAIT_FRAME: String = "res://scenes/combat/art/units/%s/idle/%s/000.png"
const OUTLINE_COLOR: Color = Color("090b0e")
const WEAPON_COLOR: Color = Color("f2e9d8")
const HEAL_COLOR: Color = Color("70c76d")
const SHIELD_COLOR: Color = Color("5cc8ff")
## 이어하기가 그대로 되돌리는 값과 그 변수의 타입(Variant.Type). 저장 파일의 값은 이 타입이어야 한다.
## 인스턴스 없이 검증하려고 타입을 적어 둔다. 변수 타입을 바꾸면 이 표도 바꾼다(unit 검사가 확인한다).
const SAVED_FIELDS: Dictionary[String, int] = {
	"cell": TYPE_VECTOR2I,
	"start_cell": TYPE_VECTOR2I,
	"facing_left": TYPE_BOOL,
	"initiative_roll": TYPE_INT,
	"movement_left": TYPE_INT,
	"action_capacity": TYPE_INT,
	"bonus_action_capacity": TYPE_INT,
	"reaction_capacity": TYPE_INT,
	"action_left": TYPE_INT,
	"bonus_action_left": TYPE_INT,
	"reaction_left": TYPE_INT,
	"overloaded": TYPE_BOOL,
	"pull_cooldown": TYPE_INT,
	"disengaged": TYPE_BOOL,
	"second_wind_left": TYPE_INT,
	"disengage_left": TYPE_INT,
	"cross_slash_left": TYPE_INT,
	"steel_charge_left": TYPE_INT,
	"battle_cry_left": TYPE_INT,
	"shield_points": TYPE_INT,
	"shield_turns": TYPE_INT,
	"battle_cry_bonus": TYPE_INT,
	"battle_cry_turns": TYPE_INT,
	"fallen": TYPE_BOOL,
	"oil_slipped": TYPE_BOOL,
	"oil_throw_left": TYPE_INT,
	"burn_stacks": TYPE_INT,
	"burn_limit": TYPE_INT,
	"burn_turns": TYPE_INT,
}
## SAVED_FIELDS 밖의 선택 필드와 기본값(#528). 형식 5를 그대로 두려고, 이 필드가 없는 옛 저장은 기본값으로 읽는다.
const OPTIONAL_FIELDS: Dictionary[String, Variant] = {"aegisal_left": 0, "moving_shot_ready": false, "moving_shot_spent": false,
	"firework_arrow_left": 1, "arrow_barrage_left": 1, "whistle_left": 1, "distracted_turns": 0,
	"stealthed": false, "stealth_left": 1, "reflex_left": 1,
	"honor_recovery_hits": 0, "vine_pull_uses": 1, "spell_slots": 3, "antlion_turns": 0, "sandstorm_turns": 0,
	"antlion_left": 1, "sandstorm_left": 1, "stone_armor_bonus": 0, "stone_armor_left": 2, "stone_fairy_left": 1,
	"crust_wave_left": 1, "free_sled_left": 1, "bonus_shove": false}
## 저장 파일의 정수 상한. 고친 저장이 끝나지 않는 턴이나 큰 목록을 만들지 않게 한다.
const SAVED_INT_LIMIT: int = 99
const SAVED_HIT_POINT_LIMIT: int = 999

class StatusEffect extends RefCounted:
	var kind: String
	var source: CombatUnit
	var turns_left: int
	## 독 중첩 제거의 건강 내성 DC. 부여한 장판 정의의 고정값을 보존한다.
	var dc: int

	func _init(effect_kind: String, caster: CombatUnit, duration: int, save_dc: int = 0) -> void:
		kind = effect_kind
		source = caster
		turns_left = duration
		dc = save_dc


@export var kind: Kind = Kind.WARRIOR
@export var is_ally: bool = true
@export var start_cell: Vector2i = Vector2i.ZERO

## 팝업이 가까이 뜰 머리의 크기(논리 px).
const HEAD_SIZE: Vector2 = Vector2(12, 12)
## 발밑에서 이보다 먼 자리에는 어떤 유닛의 그림도 닿지 않는다.
const TOUCH_REACH: float = 96.0
## 유닛 그림의 동작마다 잰 줄의 양 끝(_measure_rows).
static var _art_rows: Dictionary[String, Array] = {}

var cell: Vector2i = Vector2i.ZERO
var is_moving: bool = false:
	set(value):
		is_moving = value
		_update_animation()
var facing_left: bool = false:
	set(value):
		facing_left = value
		_update_animation()
## 겨누는 동안 그림만 돌리는 쪽(-1 왼쪽, 1 오른쪽, 0은 facing_left대로). 저장하지 않아 겨누기만 해서는 유닛의 상태가 바뀌지 않는다.
var aim_side: int = 0:
	set(value):
		if aim_side != value:
			aim_side = value
			_update_animation()
# 깊이 정렬의 기준점은 높이를 빼기 전 바닥에 두고 그림만 올린다.
var floor_offset_y: float = 0.0:
	set(value):
		floor_offset_y = value
		queue_redraw()
var body_offset_y: float = 0.0:
	set(value):
		body_offset_y = value
		queue_redraw()
## 맞았을 때 그림만 잠깐 미는 거리(#559). position·칸은 바꾸지 않는다.
var recoil_offset: Vector2 = Vector2.ZERO:
	set(value):
		recoil_offset = value
		queue_redraw()
## 공격할 때 몸을 젖히거나 내미는 거리와 기다리는 동안의 숨쉬기. 그림만 옮기고 position·칸은 바꾸지 않는다.
var pose_offset: Vector2 = Vector2.ZERO:
	set(value):
		pose_offset = value
		queue_redraw()
var initiative_roll: int = 0
var movement_left: int = MOVEMENT_PER_TURN
var action_capacity: int = 1
var bonus_action_capacity: int = 1
var reaction_capacity: int = 1
var action_left: int = 1
var bonus_action_left: int = 1
var reaction_left: int = 1
var overloaded: bool = false
var pull_cooldown: int = 0
var _lost_hit_points: int = 0
var hit_points: int = 12:
	set(value):
		if value != hit_points:
			_lost_hit_points = maxi(0, get_max_hit_points() - value)
		hit_points = value
		# 추가 행동은 begin_turn()이 다음 자기 턴부터 준다 (#410).
		if is_boss() and hit_points <= overload_threshold():
			overloaded = true
var stun_source: CombatUnit
## 중첩마다 시전자와 기간이 따로인 상태(독).
var status_effects: Array[StatusEffect] = []
## 화상(전투 시스템 기획서 6-3). 누가 붙였든 중첩이 모두 시계 하나로 타고 함께 꺼진다. CombatStatusClock.apply_burn이 붙인다.
var burn_stacks: int = 0
var burn_limit: int = CombatActionRules.BURN_LIMIT
## 앞으로 화상 피해를 받을 내 턴의 수.
var burn_turns: int = 0
var is_stunned: bool = false:
	set(value):
		is_stunned = value
		if not value:
			stun_source = null
## 풋내기 궁수의 물러서며 쏘기. 아군 궁수는 쓰지 않는다 (#528).
var disengaged: bool = false
var second_wind_left: int = 1
var disengage_left: int = 2
## 애기살 남은 발수. 애기살 급조마다 +2, 아군 궁수의 기본 공격마다 -1. 새 전투에서 0이다 (궁수 문서).
var aegisal_left: int = 0
## 무빙샷: 지금 1칸 도약할 수 있는지, 이번 턴의 첫 행동 원거리 공격을 이미 했는지. 자기 턴 시작에 모두 false다.
var moving_shot_ready: bool = false
var moving_shot_spent: bool = false
## 물약류 칸마다 아이템 id(`item_data.json`). 빈 칸은 없는 압축 목록이고 길이가 쓴 칸 수다(#575). 한도는 CombatLoot가 안다.
var potions: Array[String] = []
var cross_slash_left: int = 1
var steel_charge_left: int = 1
var battle_cry_left: int = 1
## 넘어짐(기름 미끌거림 실패). 행동·보조 행동·반응을 막고, 자기 턴 시작이나 일어서기로 풀린다 (궁수 문서).
var fallen: bool = false
## 이번 턴에 기름 장판의 미끌거림을 이미 굴렸는지. 기름 장판 전체에 대해 자기 턴마다 1회다.
var oil_slipped: bool = false
var oil_throw_left: int = 1
## 폭죽 화살의 막당 남은 횟수. 새 막에서 1로 회복한다(궁수 문서).
var firework_arrow_left: int = 1
var arrow_barrage_left: int = 1
## 효시의 전투마다 남은 횟수(궁수 문서).
var whistle_left: int = 1
## 직사 기본 공격에서 엄폐에 막혀 선택할 수 없는 대상인지(#358). 참이면 스프라이트를 회색조로 표시한다.
var is_cover_blocked: bool = false:
	set(value):
		is_cover_blocked = value
		queue_redraw()
## 산만함(효시): 이 유닛의 명중굴림·내성굴림이 불리다. 시전자(궁수) 턴 시작마다 1씩 줄고 0이면 사라진다. 시전자는 쓰러져도 유지한다.
var distracted_turns: int = 0
var distracted_source: CombatUnit
## 은신: 적이 공격·스킬의 대상으로 지정할 수 없다. 다음 자기 턴 시작, 피해를 주는 공격 동작, 전투 불능, 새 전투에서 풀린다 (궁수 문서).
var stealthed: bool = false:
	set(value):
		stealthed = value
		queue_redraw()
## 은신의 전투마다 남은 횟수.
var stealth_left: int = 1
## 반사신경의 전투마다 남은 횟수.
var reflex_left: int = 1
## 명예 회복: 이번 내 턴에 유닛에게 명중한 공격 타격 수. 턴 묶음 확정·전투 시작·전투 불능에서 0으로 돌아간다.
var honor_recovery_hits: int = 0
## 고사리 갑주 덩굴 끌기의 전투마다 남은 횟수.
var vine_pull_uses: int = 1
## 마법사의 남은 마법 슬롯(마법사 문서 「마법 슬롯」). 가득 찬 채로 시작하고 전투가 시작될 때마다 조금씩 회복한다.
var spell_slots: int = 3
## 집중마다 남은 시전자 턴(마법사 문서 「집중」). 0이면 유지하지 않는다. 자기 턴 시작마다 1씩 줄고 0이 되면 끝난다.
var antlion_turns: int = 0
var sandstorm_turns: int = 0
## 마법사 개미지옥과 모래폭풍의 전투마다 남은 횟수.
var antlion_left: int = 1
var sandstorm_left: int = 1
## 모래갑옷(마법사 문서)이 올린 AC. 0이면 걸리지 않았다. 이 유닛이 이동력을 써서 이동하면 풀린다. 강제 이동으로는 풀리지 않는다.
var stone_armor_bonus: int = 0
## 마법사 모래갑옷의 전투마다 남은 횟수.
var stone_armor_left: int = 2
## 마법사 돌멩이 요정(소환)의 전투마다 남은 횟수.
var stone_fairy_left: int = 1
## 마법사 지각 해일의 전투마다 남은 횟수.
var crust_wave_left: int = 1
## 이번 전투에서 마법 슬롯 없이 쓸 수 있는 바위 썰매의 남은 횟수. 강화한 마법사만 본다.
var free_sled_left: int = 1
## 돌멩이 요정: 이번 턴에 공격이 절대성공이라 밀치기를 한 번 쓸 수 있다.
var bonus_shove: bool = false
## 돌멩이 요정을 부른 마법사. 최대 HP와 피해 주사위를 준다. 저장하지 않고 전투를 시작하거나 이어할 때 다시 잇는다.
var summoner: CombatUnit
## 방어막. 피해를 HP보다 먼저 받는다. 성스러운 장막은 자기 턴 시작마다 shield_turns가 줄고,
## 흑요석 로브는 기간이 없어 shield_turns가 0이며 전투가 끝나면 사라진다.
var shield_points: int = 0:
	set(value):
		shield_points = value
		queue_redraw()
var shield_turns: int = 0
## 전투의 함성의 명중 보너스. 시전자의 턴 시작(쓰러졌으면 시계 슬롯)마다 battle_cry_turns가 준다.
var battle_cry_bonus: int = 0
var battle_cry_turns: int = 0
var battle_cry_source: CombatUnit
## 장비 교체는 잃은 HP를 보존한다. 최대 HP 효과는 방어구 전용이지만 무기도 같은 경로를 쓴다.
var weapon: Dictionary = {}:
	set(value):
		var lost: int = _current_lost_hit_points()
		weapon = value
		_restore_lost_hit_points(lost)
var armor: Dictionary = {}:
	set(value):
		var lost: int = _current_lost_hit_points()
		armor = value
		_restore_lost_hit_points(lost)
## 이번 런에서 자란 만큼. 아군만 저장한다.
var growth: CombatGrowth = CombatGrowth.new():
	get:
		growth.kind = kind
		growth.is_ally = is_ally
		return growth
## 능력치마다 절대성공이 되는 면의 수.
var absolute_faces: Dictionary[Ability, int]:
	get:
		return growth.absolute_faces
	set(value):
		growth.absolute_faces = value
var is_previewed: bool = false:
	set(value):
		is_previewed = value
		queue_redraw()
var is_selected: bool = false:
	set(value):
		is_selected = value
		queue_redraw()
var is_occluded: bool = false
var _silhouette: Sprite2D
var _sprite: AnimatedSprite2D
## 상태 아이콘은 pixel_art 셰이더를 쓰는 자식에, 그 위의 점과 중첩 수는 셰이더 없는 자식에 그린다.
var _status_glow_layer: Node2D
## 반짝이는 상태 id별 경과 시간(초)과 그 Tween.
var _status_flashes: Dictionary[String, float] = {}
var _status_flash_tweens: Dictionary[String, Tween] = {}
var _status_icon_layer: Node2D
var _status_text_layer: Node2D
var _attacking: bool = false
var _attack_state: String = "attack"
## 대기 동작을 시작하는 그림 번호와 그 그림 안의 진행(0 이상 1 미만)이다(#1042).
var _idle_frame: int = 0
var _idle_progress: float = 0.0
## 지금까지 만든 유닛 수. 대기 박자만 정하고, 저장하지 않으며 전투 난수를 쓰지 않는다.
static var _idle_order: int = 0
var _art_top_y: float = -28.0


## 능력치 주사위의 모양. 값은 능력치 점수나 d20 보정값이 아닌 면 수다 (#321). 면의 숫자는 CombatChecks가 정한다.
func get_ability_sides(ability: Ability) -> int:
	return growth.sides(ability)


## 정비에서 능력치 주사위를 강화한다. 최대 HP가 늘어도 잃은 HP는 그대로이고, 전투 불능은 전투 불능으로 남는다.
func upgrade_die(ability: Ability, choice: int = 0) -> bool:
	var lost: int = _current_lost_hit_points()
	if not growth.upgrade_die(ability, choice):
		return false
	_restore_lost_hit_points(lost)
	return true


## 강화하면 될 최대 HP(x)와 AC(y). 정비에서 고르기 전에 보인다.
func preview_die(ability: Ability, choice: int) -> Vector2i:
	var kept: CombatGrowth = growth
	growth = kept.previewed(ability, choice)
	var result: Vector2i = Vector2i(get_max_hit_points(), get_armor_class())
	growth = kept
	return result


## 강화한 스킬인지. 강화의 효과는 그 스킬을 처리하는 곳이 이것을 보고 정한다.
func has_upgrade(skill: String) -> bool:
	return growth.is_upgraded(skill)


## 스킬을 강화한다. 강화로 는 횟수는 다음 막을 기다리지 않고 바로 받는다.
func upgrade_skill(skill: String) -> bool:
	var before: int = CombatActionRules.full_uses(growth, skill)
	if not growth.upgrade_skill(skill):
		return false
	var gained: int = CombatActionRules.full_uses(growth, skill) - before
	if gained > 0:
		set(CombatActionRules.USE_COUNTERS[skill], CombatActionRules.uses_left(self, skill) + gained)
	return true


## 그 능력치 주사위에서 절대성공이 되는 면의 수. 강화로만 생기며(#1223), 기본 주사위에는 없다 (4-11).
func get_absolute_faces(ability: Ability) -> int:
	return growth.absolutes(ability)


## 장비가 없는 새 아군. 새 게임을 시작했을 때의 수치와 같아, 캐릭터 선택과 도움말이 스킬 수치를 보일 때 쓴다. 부른 쪽이 free한다.
static func new_ally(ally_kind: Kind) -> CombatUnit:
	var unit: CombatUnit = CombatUnit.new()
	unit.kind = ally_kind
	unit.is_ally = true
	unit.hit_points = unit.get_max_hit_points()
	return unit


static func ability_name(ability: Ability) -> String:
	return ABILITY_NAMES[ability]


static func ability_color(ability: Ability) -> Color:
	return ABILITY_COLORS[ability]


static func ability_text_color(ability: Ability) -> Color:
	return ABILITY_TEXT_COLORS[ability]


## 능력치 이름 뒤에 주사위·내성·굴림·보너스나 부호 붙은 수가 오는 자리를 찾는 정규식.
static func _build_ability_mention() -> RegEx:
	var suffixes: String = "|".join([
		"d\\d+",
		TranslationServer.tr("%d 이상").replace("+", "\\+").replace("%d", "\\d+"),
		"(?i:%s)" % TranslationServer.tr("내성"),  # 영어는 문장 안에서 소문자로 쓴다.
		TranslationServer.tr("굴림"),
		TranslationServer.tr("보너스"),
		"[+-]\\d",  # 장비 수치(예: "힘 +2").
	])
	return RegEx.create_from_string("(^|[\\s(:·\\]])(%s)(?=\\s+(?:%s))" % ["|".join(ABILITY_NAMES), suffixes])


## 툴팁·전투 로그 본문의 능력치 판정 표기(예: "힘 d20", "힘 4 이상", "민첩 내성")에 12px 아이콘과 고대비 색을 인라인으로 붙인다(#824).
static func decorate_abilities(text: String) -> String:
	if text.is_empty():
		return text
	var matches: Array[RegExMatch] = (_ability_mention.value() as RegEx).search_all(text)
	if matches.is_empty():
		return text
	var result: String = ""
	var cursor: int = 0
	for found: RegExMatch in matches:
		var name_start: int = found.get_start(2)
		var name_end: int = found.get_end(2)
		var label: String = found.get_string(2)
		var index: int = ABILITY_NAMES.find(label)
		if index < 0:
			continue
		var ability: Ability = index as Ability
		result += text.substr(cursor, name_start - cursor)
		result += "[img=12x12]%s[/img][color=#%s]%s[/color]" % [
			ability_icon_path(ability),
			ability_text_color(ability).to_html(false),
			label,
		]
		cursor = name_end
	result += text.substr(cursor)
	return result


static func ability_icon_path(ability: Ability) -> String:
	return "%s%s.png" % [ABILITY_ICON_DIR, ABILITY_IDS[ability]]


static func ability_icon(ability: Ability) -> Texture2D:
	var key: int = int(ability)
	if not _ability_icons.has(key):
		_ability_icons[key] = load(ability_icon_path(ability)) as Texture2D
	return _ability_icons[key]


static func stat_icon_path(stat_id: String) -> String:
	return "%s%s.png" % [STAT_ICON_DIR, stat_id]


static func stat_icon(stat_id: String) -> Texture2D:
	if not _stat_icons.has(stat_id):
		_stat_icons[stat_id] = load(stat_icon_path(stat_id)) as Texture2D
	return _stat_icons[stat_id]


## 유닛 그림의 한 점(그림 px, 오른쪽을 볼 때)을 칸 표면 기준 논리 px로 바꾼다.
static func frame_offset(point: Vector2, to_left: bool = false) -> Vector2:
	var offset: Vector2 = (point - SPRITE_PIVOT) * SPRITE_SCALE
	return Vector2(-offset.x, offset.y) if to_left else offset


## 초상 칸에 넣는 대기 그림. 전투 그림은 발 기준이라 그대로 넣으면 치우쳐 보인다. 세로는 그려진 부분의 가운데,
## 가로는 두 발의 가운데와 무기까지 넣은 그림의 가운데의 중간을 64×64의 중심에 둔다. 크기와 배율은 그대로다.
static func portrait_texture(art_id: String, to_left: bool = false) -> Texture2D:
	var path: String = PORTRAIT_FRAME % [art_id, "left" if to_left else "right"]
	if not _portraits.has(path):
		var frame: Texture2D = load(path) as Texture2D
		var used: Rect2i = frame.get_image().get_used_rect()
		var half: Vector2 = frame.get_size() / 2.0
		var middle: Vector2 = Vector2(used.position) + Vector2(used.size) / 2.0
		var focus: Vector2 = Vector2((middle.x + SPRITE_PIVOT.x) / 2.0, middle.y).floor()
		var portrait: AtlasTexture = AtlasTexture.new()
		portrait.atlas = frame
		portrait.region = used
		portrait.margin = Rect2(Vector2(used.position) + half - focus, frame.get_size() - Vector2(used.size))
		_portraits[path] = portrait
	return _portraits[path]


## 대기 그림에서 얼굴만 자른 한 변 side(그림 px)의 초상. 1 그림 px를 1 논리 px로 그린다.
## FACE_SIDE보다 작으면 위아래는 똑같이, 가로는 뒤통수 쪽을 덜어 낸다.
static func face_texture(art_id: String, to_left: bool, side: int = FACE_SIDE) -> Texture2D:
	var path: String = PORTRAIT_FRAME % [art_id, "left" if to_left else "right"]
	var key: String = "%s:%d" % [path, side]
	if not _faces.has(key):
		var face: AtlasTexture = AtlasTexture.new()
		face.atlas = load(path) as Texture2D
		var trim: int = FACE_SIDE - side
		var corner: Vector2i = FACES[art_id] + Vector2i(trim, floori(trim / 2.0))
		if to_left:
			corner.x = face.atlas.get_width() - corner.x - side
		face.region = Rect2(corner, Vector2.ONE * side)
		_faces[key] = face
	return _faces[key]


## 눈과 표준값에 더하는 값. 장비의 능력치 가감 합이다 (아이템 기획 폼 3장).
func get_ability_modifier(ability: Ability) -> int:
	return _equipment_stat(ABILITY_MODIFIER_KEYS[ability])


## 능력치 이름 없는 주사위 표기(`d20`, `d20+2`, #795).
static func ability_die_text(unit: CombatUnit, ability: Ability) -> String:
	var modifier: int = unit.get_ability_modifier(ability)
	return "d%d%s" % [unit.get_ability_sides(ability), "" if modifier == 0 else "%+d" % modifier]


## 패널·호버의 능력치 표기. 장비 가감이 있으면 `힘 d20+2`처럼 덧붙인다 (#456).
static func ability_text(unit: CombatUnit, ability: Ability) -> String:
	return "%s %s" % [ABILITY_NAMES[ability], ability_die_text(unit, ability)]


## 이름 뒤에 주격 조사 이/가를 붙인다. 숫자로 끝나면 읽은 소리를 따른다(1000 → 천 → 이, #415).
## 한국어가 아닌 화면에서는 이름만 돌려준다.
static func with_subject_particle(display_name: String) -> String:
	if display_name.is_empty() or not LocalizedValue.is_source_language():
		return display_name
	var last: int = display_name.unicode_at(display_name.length() - 1)
	var has_final: bool
	if last >= 0xAC00 and last <= 0xD7A3:
		has_final = (last - 0xAC00) % 28 != 0
	elif last >= 0x30 and last <= 0x39:
		# 0(영·십·백·천·만)과 1·3·6·7·8은 받침이 있다.
		has_final = char(last) in "013678"
	else:
		return display_name + "(이)가"  # NO_TRANSLATE: 한국어 조사 규칙
	return display_name + ("이" if has_final else "가")  # NO_TRANSLATE: 한국어 조사 규칙


## 현재 일반 무기는 직업의 기본 대검·활을 강화하는 장비다. 실제 대상 거리로 유형을 바꾸지 않는다.
## 아군 궁수는 임시로 솜씨, 풋내기 궁수는 민첩이다 (능력치 기획서 4-2·7장, #386).
func get_attack_ability() -> Ability:
	return int(CombatUnitDefinitions.for_unit(kind, is_ally).get("attack_ability", Ability.STRENGTH)) as Ability


func is_ranged_attack() -> bool:
	return bool(CombatUnitDefinitions.for_unit(kind, is_ally).get("is_ranged", get_attack_range() > 1))


func get_defense_bonus() -> int:
	if has_fixed_stats():
		return int(CombatUnitDefinitions.for_unit(kind, is_ally).get("defense_bonus", 0))
	return _equipment_stat("defense_bonus")


## 아군의 AC = max(1, 민첩 단계 + 직업의 기본 AC + 방어 가산). 몬스터와 소환수는 정의의 고정 수치다. 모래갑옷 보너스는 그 뒤에 더한다 (4-3, 7장).
## 팔랑크스 보너스는 CombatGrid.armor_class에서 별도로 더한다.
func get_armor_class() -> int:
	var armor_class: int
	if has_fixed_stats():
		armor_class = int(CombatUnitDefinitions.for_unit(kind, is_ally)["armor_class"])
	else:
		armor_class = maxi(1, CombatChecks.step(get_ability_sides(Ability.AGILITY))
			+ int(CombatUnitDefinitions.for_unit(kind, is_ally).get("base_armor_class", 0)) + get_defense_bonus())
	return armor_class + stone_armor_bonus


## 아군의 최대 HP = max(1, 건강 면 수 + 기본값 + 장비의 최대 HP) (능력치 기획서 4-6·4-9).
## 돌멩이 요정은 부른 마법사의 솜씨 주사위 면 수다.
func get_max_hit_points() -> int:
	if is_summon() and is_instance_valid(summoner):
		return summoner.get_ability_sides(Ability.FINESSE)
	if has_fixed_stats():
		return maxi(1, int(CombatUnitDefinitions.for_unit(kind, is_ally)["max_hit_points"]))
	return maxi(1, get_ability_sides(Ability.HEALTH)
		+ CombatUnitDefinitions.ally_base_hit_points + _equipment_stat("max_hit_points"))


## 최대 HP를 바꾸기 전의 잃은 HP. 최소 1 보정으로 숨은 손실(`_lost_hit_points`)도 포함한다.
func _current_lost_hit_points() -> int:
	return maxi(_lost_hit_points, get_max_hit_points() - hit_points)


## 최대 HP가 바뀐 뒤 잃은 HP를 그대로 둔다. 쓰러진 유닛은 0 그대로다.
func _restore_lost_hit_points(lost: int) -> void:
	if hit_points > 0:
		hit_points = maxi(1, get_max_hit_points() - lost)
		# 최소 1 보정 전의 손실을 다음 장비 교체에도 보존한다.
		_lost_hit_points = lost
	queue_redraw()


func get_attack_bonus() -> int:
	if has_fixed_stats():
		return int(CombatUnitDefinitions.for_unit(kind, is_ally)["attack_bonus"])
	return _equipment_stat("attack_bonus")


## 명중굴림의 가산. 명중 가산에 전투의 함성과 강화한 성스러운 장막을 더한다. DC에는 둘 다 더하지 않는다.
func get_hit_bonus() -> int:
	return get_attack_bonus() + battle_cry_bonus + get_veil_hit_bonus()


## 강화한 성스러운 장막: 방어막이 있는 동안의 명중 보너스.
func get_veil_hit_bonus() -> int:
	return CombatActionRules.HOLY_VEIL_HIT_BONUS if shield_points > 0 and has_upgrade("holy_veil") else 0


## 강화한 전투의 함성: 외친 전사의 의지 단계만큼 피해가 커진다.
func get_battle_cry_damage() -> int:
	if battle_cry_turns <= 0 or battle_cry_source == null or not battle_cry_source.has_upgrade("battle_cry"):
		return 0
	return CombatChecks.step(battle_cry_source.get_ability_sides(Ability.WILL))


func get_damage_bonus() -> int:
	if has_fixed_stats():
		return int(CombatUnitDefinitions.for_unit(kind, is_ally)["damage_bonus"])
	# 아군의 피해 보정은 장비에서만 온다. 일반 피해는 장비의 능력치 가감을 반영한 피해 굴림값에 피해 보정을 더한다(최소 1, #407 답 3번).
	return _equipment_stat("damage_bonus")


func _equipment_stat(stat: String) -> int:
	return CombatLoot.stat_of(weapon, stat) + CombatLoot.stat_of(armor, stat)


func get_attack_range() -> int:
	var base: int = int(CombatUnitDefinitions.for_unit(kind, is_ally)["attack_range"])
	return maxi(1, base + int(CombatLoot.weapon_property(self, "attack_range_bonus", 0)))


## 민첩 굴림값 = max(1, 눈 + 장비의 민첩 가감). 아직 굴리지 않은 소환 유닛은 initiative_roll이 0이라 그대로 둔다.
func get_initiative() -> int:
	return initiative_roll if initiative_roll == 0 else maxi(1, initiative_roll + get_ability_modifier(Ability.AGILITY))


func get_display_name() -> String:
	return CombatUnitDefinitions.text_of(CombatUnitDefinitions.for_unit(kind, is_ally), "name")


func get_short_name() -> String:
	return CombatUnitDefinitions.text_of(CombatUnitDefinitions.for_unit(kind, is_ally), "short_name")


func get_art_id() -> String:
	return str(CombatUnitDefinitions.for_unit(kind, is_ally)["art_id"])


func get_status_label_y() -> float:
	return _art_top_y + body_offset_y - 9.0


## 몸 가운데(유닛 좌표). 새끼 거미처럼 키가 작은 유닛은 그림의 높이에 맞춰 낮춘다.
func body_center() -> Vector2:
	var center: Vector2 = frame_offset(BODY_POINT)
	return Vector2(center.x, floor_offset_y + maxf(center.y, _art_top_y * 0.55))


## 맵 좌표 point에서 margin 안에 이 유닛의 그림이 있는지.
func covers(point: Vector2, margin: float = 0.0) -> bool:
	if _sprite == null or hit_points <= 0 or not is_visible_in_tree():
		return false
	var local: Vector2 = _sprite.transform.affine_inverse() * (point - position) - _sprite.offset
	var reach: float = margin / SPRITE_SCALE
	var texture: Texture2D = _sprite.sprite_frames.get_frame_texture(_sprite.animation, _sprite.frame)
	if texture == null or not Rect2(Vector2.ZERO, texture.get_size()).grow(reach).has_point(local):
		return false
	var image: Image = CombatMap.art_image(texture)
	var bounds: Rect2i = Rect2i(Vector2i.ZERO, image.get_size())
	for offset: Vector2 in ([Vector2.ZERO, Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN] as Array[Vector2]):
		var pixel: Vector2i = Vector2i((local + offset * reach).floor())
		if bounds.has_point(pixel) and image.get_pixelv(pixel).a > 0.0:
			return true
	return false


## 이 유닛의 그림이 rect(맵 좌표)에 걸치는지. 선 자세와, 움직이는 중이면 그 동작의 모든 장을 본다. 휘두르는 칼이 뒤이어 숫자를 지나지 않게 한다.
## 줄마다 왼쪽 끝부터 오른쪽 끝까지를 몸으로 친다. 팔과 무기 사이의 틈에 숫자가 끼지 않는다.
func occupies(rect: Rect2) -> bool:
	return body_shapes().any(func(shape: ArtShape) -> bool: return shape.meets(rect))


## occupies()가 보는 그림들. 여러 자리를 한꺼번에 잴 때 한 번만 만든다.
func body_shapes() -> Array[ArtShape]:
	var idle: StringName = "idle_left" if looks_left() else "idle_right"
	var rest: Transform2D = Transform2D(0.0, _sprite.scale, 0.0, Vector2(0, floor_offset_y + body_offset_y))
	var shapes: Array[ArtShape] = [_art_shape(idle, rest)]
	if _sprite.animation != idle:
		shapes.append(_art_shape(_sprite.animation, rest))
	if _art_place() != rest:
		shapes.append(_art_shape(_sprite.animation, _art_place()))
	return shapes


## 이번 프레임에 그림이 그려질 자리(유닛 좌표). _sprite의 자리는 _draw()에서야 바뀐다.
func _art_place() -> Transform2D:
	return Transform2D(0.0, _sprite.scale, 0.0, Vector2(0, floor_offset_y + body_offset_y) + recoil_offset + pose_offset)


## 지금 그려진 그림 그대로 rect(맵 좌표)에 닿는지.
func touches(rect: Rect2) -> bool:
	return rect.intersects(Rect2(position, Vector2.ZERO).grow(TOUCH_REACH)) and _art_shape(_sprite.animation, _art_place(), _sprite.frame).meets(rect)


## 상태 아이콘이 rect(맵 좌표)에 닿는지.
func has_icons_over(rect: Rect2) -> bool:
	return not get_status_icons().is_empty() and Rect2(overhead_rect().position + position, overhead_rect().size).intersects(rect)


## 걷거나 휘두르는 그림인지.
func is_acting() -> bool:
	return not _sprite.animation.begins_with("idle")


## 한 자세로 그려진 그림이 맵에서 차지하는 줄들.
class ArtShape extends RefCounted:
	var rows: Array[Vector2i]
	var bounds: Rect2
	var to_art: Transform2D

	func meets(rect: Rect2) -> bool:
		return way_out(rect, true) > 0.0

	## rect가 그림에 닿지 않으면 0, 닿으면 위(up)나 아래로 적어도 이만큼 가야 벗어난다.
	func way_out(rect: Rect2, up: bool) -> float:
		if not bounds.intersects(rect):
			return 0.0
		var area: Rect2 = to_art * rect
		var first: int = maxi(floori(area.position.y), 0)
		var last: int = mini(ceili(area.end.y), rows.size()) - 1
		for step: int in range(last - first + 1):
			var y: int = first + step if up else last - step
			if rows[y].x < area.end.x and rows[y].y > area.position.x:
				return maxf(0.01, (area.end.y - y if up else y + 1 - area.position.y) * bounds.size.y / rows.size())
		return 0.0


## frame이 -1이면 그 동작의 모든 장을 겹쳐 본다.
func _art_shape(animation: StringName, place: Transform2D, frame: int = -1) -> ArtShape:
	var key: String = "%s/%s/%d" % [get_art_id(), animation, frame]
	if not _art_rows.has(key):
		_art_rows[key] = _measure_rows(_sprite.sprite_frames, animation, frame)
	var shape: ArtShape = ArtShape.new()
	shape.rows = _art_rows[key]
	var to_map: Transform2D = Transform2D(0.0, position) * place * Transform2D(0.0, _sprite.offset)
	shape.to_art = to_map.affine_inverse()
	shape.bounds = to_map * Rect2(Vector2.ZERO, _sprite.sprite_frames.get_frame_texture(animation, 0).get_size())
	return shape


## 동작의 모든 장(only가 있으면 그 장만)을 겹쳤을 때 줄마다 칠해진 픽셀의 왼쪽 끝과 오른쪽 끝. 빈 줄은 어디에도 걸치지 않는 값이다.
static func _measure_rows(frames: SpriteFrames, animation: StringName, only: int) -> Array[Vector2i]:
	var rows: Array[Vector2i] = []
	for y: int in range(frames.get_frame_texture(animation, 0).get_height()):
		var row: Vector2i = Vector2i(1 << 20, -(1 << 20))
		for frame: int in range(frames.get_frame_count(animation)) if only < 0 else [only]:
			var image: Image = CombatMap.art_image(frames.get_frame_texture(animation, frame))
			var line: Rect2i = image.get_region(Rect2i(0, y, image.get_width(), 1)).get_used_rect()
			if line.has_area():
				row = Vector2i(mini(row.x, line.position.x), maxi(row.y, line.end.x))
		rows.append(row)
	return rows


## 머리(그림 꼭대기에서 HEAD_SIZE만큼)와 그 위 HP 바·상태 아이콘의 자리(맵 좌표). 팝업이 여기 가까이에 뜬다.
func head_rect() -> Rect2:
	var head: Rect2 = Rect2(Vector2(-HEAD_SIZE.x / 2.0, floor_offset_y + body_offset_y + _art_top_y), HEAD_SIZE).merge(overhead_rect())
	return Rect2(head.position + position, head.size)


## 머리 위 HP 바의 화면 자리.
func bar_screen_rect() -> Rect2:
	return get_global_transform_with_canvas() * Rect2(-9, floor_offset_y + get_status_label_y() + 4, 18, 4)


## HP 바와 그 위 상태 아이콘이 함께 차지하는 화면 자리.
func overhead_screen_rect() -> Rect2:
	return get_global_transform_with_canvas() * overhead_rect()


## overhead_screen_rect의 유닛 좌표.
func overhead_rect() -> Rect2:
	var result: Rect2 = Rect2(-9, floor_offset_y + get_status_label_y() + 4, 18, 4)
	for slot: Dictionary in get_status_layout(get_status_icons()):
		result = result.merge(slot["rect"] as Rect2)
	return result


## HP 바에서 HP와 방어막이 차지하는 비율(x=HP, y=방어막, #457). 방어막은 HP 뒤에 이어 그린다.
## HP와 방어막 합이 최대 HP를 넘으면 바 전체를 합에 맞춘다. 그래서 만피에 방어막을 받으면 초록이 줄어 보인다.
func get_bar_fractions() -> Vector2:
	var total: float = float(maxi(get_max_hit_points(), hit_points + shield_points))
	return Vector2(hit_points / total, shield_points / total)


## 유닛 위에 아이콘으로 보이는 상태 항목(#963). 각 항목은 status_entries의 id·label·tooltip을 가진다.
func get_status_icons() -> Array[Dictionary]:
	return CombatStatusClock.overhead_status_entries(self)


## 상태 아이콘 줄의 칸. rect는 유닛 좌표(floor_offset_y 포함)이고, 아이콘 칸은 항목 하나, 점 셋 칸(more)은 숨은 항목 모두를 가진다.
## 그리기·호버·팝업 배치가 모두 이 배치를 쓴다.
func get_status_layout(entries: Array[Dictionary]) -> Array[Dictionary]:
	var slots: Array[Dictionary] = []
	if entries.is_empty():
		return slots
	# 줄의 폭이 칸 하나(32 논리px)를 넘으면 옆 칸 유닛의 아이콘을 덮는다. 그래서 점 셋도 한 칸으로 센다.
	var shown: int = entries.size() if entries.size() <= STATUS_ICON_LIMIT else STATUS_ICON_LIMIT - 1
	var hidden: Array[Dictionary] = []
	hidden.assign(entries.slice(shown))
	var width: float = shown * (STATUS_ICON_SIZE + 1.0) - 1.0 + (0.0 if hidden.is_empty() else STATUS_MORE_GAP + STATUS_MORE_WIDTH)
	# 아이콘 아래 1 논리px을 비우고 HP 바(get_status_label_y() + 4) 위에 둔다.
	var top: float = floor_offset_y + get_status_label_y() - 5.0
	var x: float = floorf(-width / 2.0)
	for index: int in range(shown):
		slots.append({"rect": Rect2(x, top, STATUS_ICON_SIZE, STATUS_ICON_SIZE), "entries": [entries[index]]})
		x += STATUS_ICON_SIZE + 1.0
	if not hidden.is_empty():
		x += STATUS_MORE_GAP - 1.0
		slots.append({"rect": Rect2(x, top, STATUS_MORE_WIDTH, STATUS_ICON_SIZE), "entries": hidden, "more": true})
	return slots


## 상태 아이콘 줄이 차지하는 화면 영역. 아이콘이 없으면 빈 Rect2다.
func get_status_area() -> Rect2:
	var slots: Array[Dictionary] = get_status_layout(get_status_icons())
	if slots.is_empty():
		return Rect2()
	var area: Rect2 = slots[0]["rect"]
	for slot: Dictionary in slots:
		area = area.merge(slot["rect"])
	return get_global_transform_with_canvas() * area


## local_point(유닛 좌표) 아래 상태 아이콘 칸. 없으면 빈 Dictionary다. 점 셋 칸은 숨은 상태 모두를 가진다.
func status_slot_at(local_point: Vector2) -> Dictionary:
	for slot: Dictionary in get_status_layout(get_status_icons()):
		if (slot["rect"] as Rect2).has_point(local_point):
			return slot
	return {}


## 상태 그림. 유닛 정보에만 보이는 상태도 같은 폴더에 있고, 팝업과 뜻이 같은 것(팔랑크스, 애기살, 명예 회복, 독 면역)은 팝업 그림을 쓴다.
static func status_icon(status_id: String) -> Texture2D:
	if not _status_icons.has(status_id):
		var path: String = "%s%s.png" % [STATUS_ICON_DIR, status_id]
		_status_icons[status_id] = load(path if ResourceLoader.exists(path) else "%s%s.png" % [POPUP_ICON_DIR, status_id]) as Texture2D
	return _status_icons[status_id]


func get_status_count(kind_name: String) -> int:
	if kind_name == "burn":
		return burn_stacks
	var count: int = 0
	for effect: StatusEffect in status_effects:
		if effect.kind == kind_name:
			count += 1
	return count


## 아군 소환수(돌멩이 요정)인지. 파티가 아니라 전투 안에서만 있고 승패 판정에서 빠진다(마법사 문서).
func is_summon() -> bool:
	return is_ally and CombatUnitDefinitions.is_summon(kind)


## 정의의 고정 수치(최대 HP·AC·명중·피해 가산)를 쓰는지. 몬스터와 아군 소환수는 능력치 주사위·장비와 무관하다.
func has_fixed_stats() -> bool:
	return not is_ally or is_summon()


func is_boss() -> bool:
	return not is_ally and bool(CombatUnitDefinitions.for_unit(kind, false).get("boss", false))


## 밀치기·끌기·돌진·바위 같은 강제 이동으로 옮겨지지 않는지. 보스만 해당한다(#1188). 스스로 하는 이동은 막지 않는다.
func is_push_immune() -> bool:
	return is_boss()


## 과부하가 켜지는 HP(최대 HP의 절반). HP setter와 과부하 표시(#503)가 같이 쓴다.
func overload_threshold() -> int:
	return get_max_hit_points() / 2


## 기름 장판에 미끄러지지 않는지. 보스가 그렇다.
func is_slip_immune() -> bool:
	return is_boss()


func is_poison_immune() -> bool:
	return not is_ally and bool(CombatUnitDefinitions.for_unit(kind, false).get("poison_immune", false))


func can_drop_extra_reward() -> bool:
	return not is_ally and bool(CombatUnitDefinitions.for_unit(kind, false).get("extra_reward", true))


func get_movement() -> int:
	var base: int = int(CombatUnitDefinitions.for_unit(kind, is_ally).get("movement", MOVEMENT_PER_TURN))
	if is_ally:
		return maxi(1, base + _equipment_stat("max_movement"))
	return base


## 자기 턴 시작에 처리하는 상태. 자원은 채우지 않는다(3-3). 과부하의 추가 행동(+1, #410)만 여기서 더한다.
func begin_turn() -> void:
	disengaged = false
	moving_shot_ready = false
	moving_shot_spent = false
	pull_cooldown = maxi(0, pull_cooldown - 1)
	if overloaded:
		action_left += 1


## 턴 자원 4종을 채운다. 자기 턴 묶음이 확정될 때와 전투·스테이지 시작에 부른다(3-3).
func refill_turn_resources() -> void:
	movement_left = get_movement()
	action_left = action_capacity
	bonus_action_left = bonus_action_capacity
	reaction_left = reaction_capacity
	bonus_shove = false


func begin_stage(restore_act: bool) -> void:
	overloaded = false
	pull_cooldown = 0
	if restore_act:
		hit_points = get_max_hit_points()
		CombatActionRules.restore_uses(self)
	CombatActionRules.restore_combat_uses(self)
	# 물약은 막을 시작할 때도 현재 개수를 유지한다.
	CombatStatusClock.clear_on_stage_start(self)
	is_selected = false
	is_previewed = false
	begin_turn()
	refill_turn_resources()


## 화상을 끈다. 기름불로 오른 상한도 함께 돌아간다.
func clear_burn() -> void:
	burn_stacks = 0
	burn_limit = CombatActionRules.BURN_LIMIT
	burn_turns = 0


## 방어막·전투의 함성·산만함·모래갑옷. 전투 전환과 전투 불능에서 지운다.
func clear_unit_effects() -> void:
	shield_points = 0
	shield_turns = 0
	battle_cry_bonus = 0
	battle_cry_turns = 0
	battle_cry_source = null
	distracted_turns = 0
	distracted_source = null
	honor_recovery_hits = 0
	stone_armor_bonus = 0


## 이 집중을 유지할 남은 턴. 0이면 유지하지 않는다.
func concentration_left(skill: String) -> int:
	return get(CombatActionRules.CONCENTRATION_COUNTERS[skill])


## 지금 유지하는 집중 스킬.
func concentrations() -> Array[String]:
	var held: Array[String] = []
	for skill: String in CombatActionRules.CONCENTRATION_COUNTERS:
		if concentration_left(skill) > 0:
			held.append(skill)
	return held


## 그 종류(아이템 id)의 물약 칸 수.
func potion_count(id: String) -> int:
	return potions.count(id)


## 그 종류의 마지막 칸 하나를 뺀다. 남은 칸은 순서를 지키고 앞으로 당긴다. 없으면 false.
func take_potion(id: String) -> bool:
	var slot: int = potions.rfind(id)
	if slot < 0:
		return false
	potions.remove_at(slot)
	return true


## 이어하기용 상태. 다른 유닛은 전투 유닛 목록의 번호로 적고, 없으면 -1이다.
func save_state(units: Array[CombatUnit]) -> Dictionary:
	var statuses: Array = []
	for effect: StatusEffect in status_effects:
		statuses.append([effect.kind, units.find(effect.source), effect.turns_left, effect.dc])
	var data: Dictionary = {"kind": kind, "ally": is_ally, "weapon": weapon, "armor": armor,
		"hit_points": hit_points, "lost_hit_points": _lost_hit_points, "stunned": is_stunned,
		"stun_source": units.find(stun_source), "statuses": statuses,
		"battle_cry_source": units.find(battle_cry_source), "distracted_source": units.find(distracted_source),
		"potions": potions.duplicate()}
	for field: String in SAVED_FIELDS:
		data[field] = get(field)
	for field: String in OPTIONAL_FIELDS:
		data[field] = get(field)
	if not has_fixed_stats():
		data["growth"] = growth.save_state()
	return data


## save_state()의 값으로 되돌린다. 장비·HP setter가 바꾸는 HP·과부하는 뒤에서 덮는다.
func load_state(data: Dictionary, units: Array[CombatUnit]) -> void:
	# 장비 setter가 최대 HP를 세므로 자란 주사위를 먼저 되돌린다.
	if data.has("growth"):
		growth = CombatGrowth.restore(data.growth, data.kind, SAVED_INT_LIMIT)
	armor = data.armor
	weapon = data.weapon
	hit_points = data.hit_points
	potions.assign(data.potions)
	for field: String in SAVED_FIELDS:
		set(field, data[field])
	for field: String in OPTIONAL_FIELDS:
		set(field, data.get(field, OPTIONAL_FIELDS[field]))
	_lost_hit_points = data.lost_hit_points
	is_stunned = data.stunned
	stun_source = units[data.stun_source] if data.stun_source >= 0 else null
	battle_cry_source = units[data.battle_cry_source] if data.battle_cry_source >= 0 else null
	var distracted: int = data.get("distracted_source", -1)
	distracted_source = units[distracted] if distracted >= 0 else null
	status_effects.clear()
	for saved: Array in data.statuses:
		var effect: StatusEffect = StatusEffect.new(saved[0], units[saved[1]], saved[2], saved[3])
		status_effects.append(effect)


## 집중은 살아 있고 기절하지 않은 유닛이 배운 스킬만 정해진 턴 안에서 유지하고, 둘을 함께 유지하려면 두 우물이 있어야 한다.
static func _valid_concentrations(data: Dictionary, growth_state: CombatGrowth) -> bool:
	var held: int = 0
	for skill: String in CombatActionRules.CONCENTRATION_COUNTERS:
		var left: int = data.get(CombatActionRules.CONCENTRATION_COUNTERS[skill], 0)
		if left == 0:
			continue
		held += 1
		if (left > CombatActionRules.max_concentration_turns(skill) or growth_state.tree() == null
				or skill not in growth_state.tree().skills or not growth_state.knows(skill)):
			return false
	return held == 0 or (data.hit_points > 0 and not data.stunned and (held == 1 or growth_state.knows("two_wells")))


## 저장 파일의 값을 load_state()에 넘겨도 되는지. 장비의 내용은 CombatLoot가 확인한다.
## 타입은 SAVED_FIELDS의 표와 비교하므로 유닛 인스턴스가 필요 없다. count는 전투 유닛 수다. growth_state는 이미 확인한 이 유닛의 성장이고, 없으면 여기서 확인한다.
static func is_valid_state(data: Variant, count: int, map_size: Vector2i, growth_state: CombatGrowth = null) -> bool:
	if growth_state == null:
		growth_state = saved_growth(data, SAVED_INT_LIMIT)
	if growth_state == null:
		return false
	if not (data is Dictionary and data.get("kind") is int and data.kind in Kind.values() and data.get("ally") is bool
			and data.get("weapon") is Dictionary and data.get("armor") is Dictionary
			and data.get("hit_points") is int and data.hit_points >= 0 and data.hit_points <= SAVED_HIT_POINT_LIMIT
			and data.get("lost_hit_points") is int and data.lost_hit_points >= 0
			and data.lost_hit_points <= SAVED_HIT_POINT_LIMIT and data.get("stunned") is bool
			and _valid_index(data.get("stun_source"), count, true) and (not data.stunned or data.stun_source >= 0)
			and _valid_index(data.get("battle_cry_source"), count, true)
			and data.get("statuses") is Array and data.statuses.size() <= CombatStatusClock.POISON_LIMIT
			and data.get("potions") is Array and data.potions.size() <= SAVED_INT_LIMIT
			and data.potions.all(func(id: Variant) -> bool: return id is String)):
		return false
	for field: String in SAVED_FIELDS:
		var value: Variant = data.get(field)
		if typeof(value) != SAVED_FIELDS[field] or value is int and (value < 0 or value > SAVED_INT_LIMIT):
			return false
	for field: String in OPTIONAL_FIELDS:
		if not data.has(field):
			continue
		var optional: Variant = data[field]
		if typeof(optional) != typeof(OPTIONAL_FIELDS[field]) or optional is int and (optional < 0 or optional > SAVED_INT_LIMIT):
			return false
	if (data.get("arrow_barrage_left", 1) > 1 or data.get("spell_slots", 0) > CombatActionRules.SPELL_SLOTS
			or not _valid_concentrations(data, growth_state)
			or ["stone_armor", "antlion", "sandstorm"].any(func(action: String) -> bool:
				return data.get(CombatActionRules.USE_COUNTERS[action], 0) > CombatActionRules.full_uses(growth_state, action))
			or data.get("reflex_left", 0) > CombatActionRules.full_uses(growth_state, "reflex")
			or data.get("stone_fairy_left", 0) > CombatActionRules.full_uses(growth_state, "stone_fairy")
			or data.get("crust_wave_left", 0) > CombatActionRules.full_uses(growth_state, "crust_wave")
			or data.get("free_sled_left", 0) > 1
			or data.get("bonus_shove", false) and not (data.kind == Kind.STONE_FAIRY and data.ally)
			or data.get("stone_armor_bonus", 0) > CombatActionRules.MAX_STONE_ARMOR_BONUS
			or data.get("stone_armor_bonus", 0) > 0 and data.hit_points <= 0):
		return false
	var area: Rect2i = Rect2i(Vector2i.ZERO, map_size)
	if not area.has_point(data.cell) or not area.has_point(data.start_cell):
		return false
	# 방어막은 3턴, 전투의 함성은 2턴(절대성공이면 3턴)이다. 기간이 남은 효과만 값과 시전자를 가진다.
	# 기간 없는 방어막은 흑요석 로브를 입은 유닛만 지능 주사위 눈까지 가진다.
	var robe_shield: bool = (data.shield_turns == 0 and CombatLoot.is_obsidian_robe(data.armor)
		and data.shield_points <= CombatChecks.highest_value(growth_state.sides(Ability.INTELLIGENCE)))
	if (data.shield_turns > CombatActionRules.SHIELD_TURNS
			or not robe_shield and (data.shield_turns == 0) != (data.shield_points == 0)
			or data.battle_cry_turns > CombatActionRules.BATTLE_CRY_ABSOLUTE_TURNS or (data.battle_cry_turns == 0) != (data.battle_cry_source == -1)
			or (data.battle_cry_turns == 0) != (data.battle_cry_bonus == 0)):
		return false
	# 산만함(효시)은 2턴이고, 기간이 남은 효과만 시전자를 가진다. 키가 없는 옛 저장은 산만함 없음이다.
	var distracted_from: Variant = data.get("distracted_source", -1)
	if (not _valid_index(distracted_from, count, true) or data.get("distracted_turns", 0) > CombatActionRules.DISTRACTION_TURNS
			or (data.get("distracted_turns", 0) == 0) != (distracted_from == -1)):
		return false
	# 타지 않는 유닛은 상한이 평소 값이고, 기름불의 상한은 불이 꺼질 때 함께 돌아간다.
	if (data.burn_stacks > data.burn_limit or data.burn_turns > CombatActionRules.BURN_TURNS or (data.burn_stacks == 0) != (data.burn_turns == 0)
			or data.burn_limit != CombatActionRules.BURN_LIMIT and (data.burn_stacks == 0 or data.burn_limit != CombatActionRules.OIL_BURN_LIMIT)):
		return false
	return (data.statuses as Array).all(func(saved: Variant) -> bool:
		return (saved is Array and saved.size() == 4 and saved[0] == "poison"
			and _valid_index(saved[1], count, false) and saved[2] is int and saved[2] >= 0 and saved[2] <= 4
			and saved[3] is int and saved[3] > 0 and saved[3] <= SAVED_INT_LIMIT))


## 저장한 유닛의 성장. 몬스터와 소환수는 자라지 않아 저장에도 없다. 저장이 잘못됐거나 깬 스테이지 수(earned)보다 많이 자랐으면 null이다.
static func saved_growth(data: Variant, earned: int) -> CombatGrowth:
	if not (data is Dictionary and data.get("kind") is int and data.kind in Kind.values() and data.get("ally") is bool):
		return null
	if data.ally and CombatUnitDefinitions.is_playable_ally(data.kind):
		return CombatGrowth.restore(data.get("growth"), data.kind, earned)
	if data.has("growth"):
		return null
	var none: CombatGrowth = CombatGrowth.new()
	none.kind = data.kind
	none.is_ally = data.ally
	return none


static func _valid_index(value: Variant, count: int, optional: bool) -> bool:
	return value is int and value >= (-1 if optional else 0) and value < count


func spend_movement(cost: int) -> bool:
	if cost <= 0 or cost > movement_left:
		return false
	movement_left -= cost
	return true


func spend_resource(resource: TurnResource) -> bool:
	match resource:
		TurnResource.ACTION:
			if action_left == 0:
				return false
			action_left -= 1
		TurnResource.BONUS_ACTION:
			if bonus_action_left == 0:
				return false
			bonus_action_left -= 1
		TurnResource.REACTION:
			if reaction_left == 0:
				return false
			reaction_left -= 1
		_:
			return false
	return true


func has_available_turn_action(
	has_move_destination: bool, has_action_target: bool, has_bonus_action_target: bool
) -> bool:
	# 반응은 자기 턴의 종료 가능 여부에 영향을 주지 않는다.
	return (movement_left > 0 and has_move_destination
		or action_left > 0 and has_action_target
		or bonus_action_left > 0 and has_bonus_action_target)


func _ready() -> void:
	facing_left = not is_ally
	_sprite = AnimatedSprite2D.new()
	_sprite.name = "Sprite"
	_sprite.centered = false
	_sprite.offset = -SPRITE_PIVOT
	_sprite.scale = Vector2.ONE * SPRITE_SCALE
	_sprite.material = art_material()
	_sprite.sprite_frames = SpriteFrames.new()
	_sprite.sprite_frames.remove_animation("default")
	# 황금비의 배수는 몇 명이 서 있어도 0~1에 고르게 흩어진다. 눈에 띄는 것은 그림이 바뀌는 순간이라 그림 안의 진행을 흩는다.
	# 속도는 다른 무리수로 흩어, 바뀌는 순간이 가까운 두 유닛의 속도까지 비슷해지지 않게 한다.
	_idle_order += 1
	_idle_frame = _idle_order % 2
	_idle_progress = fposmod(_idle_order * 0.6180339887, 1.0)
	var idle_fps: float = IDLE_FPS * (1.0 + IDLE_FPS_SPREAD * (2.0 * fposmod(_idle_order * 1.4142135624, 1.0) - 1.0))
	var unit_id: String = get_art_id()
	_art_top_y = 0.0
	for state: String in ["idle", "move", "attack", BASH_STATE]:
		# 활 후려치기 자세는 궁수만 있다.
		if state == BASH_STATE and not ResourceLoader.exists("res://scenes/combat/art/units/%s/%s/right/000.png" % [unit_id, state]):
			continue
		for direction: String in ["left", "right"]:
			var animation: StringName = state + "_" + direction
			_sprite.sprite_frames.add_animation(animation)
			var speed: float = idle_fps if state == "idle" else CombatPresentation.fps(24.0 if state == "move" else 12.0)
			_sprite.sprite_frames.set_animation_speed(animation, speed)
			_sprite.sprite_frames.set_animation_loop(animation, state not in ["attack", BASH_STATE])
			var swing_times: Array = SWING_FRAME_TIMES.get(unit_id, []) if state == "attack" else []
			for frame: int in range(2 if swing_times.is_empty() else swing_times.size()):
				var texture: Texture2D = load("res://scenes/combat/art/units/%s/%s/%s/%03d.png" % [
					unit_id, state, direction, frame]) as Texture2D
				var frame_time: float = 1.0 if swing_times.is_empty() else CombatPresentation.duration(swing_times[frame]) * speed
				_sprite.sprite_frames.add_frame(animation, texture, frame_time)
				_art_top_y = minf(_art_top_y, (texture.get_image().get_used_rect().position.y - SPRITE_PIVOT.y) * SPRITE_SCALE)
	add_child(_sprite)
	_silhouette = Sprite2D.new()
	_silhouette.centered = false
	_silhouette.offset = _sprite.offset
	_silhouette.scale = _sprite.scale
	_silhouette.z_index = 1
	_silhouette.visible = false
	var outline: ShaderMaterial = ShaderMaterial.new()
	outline.shader = preload("res://scenes/combat/art/unit_outline.gdshader")
	_silhouette.material = outline
	add_child(_silhouette)
	_status_glow_layer = Node2D.new()
	_status_glow_layer.name = "StatusGlow"
	var additive: CanvasItemMaterial = CanvasItemMaterial.new()
	additive.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_status_glow_layer.material = additive
	_status_glow_layer.draw.connect(_draw_status_glow)
	add_child(_status_glow_layer)
	_status_icon_layer = Node2D.new()
	_status_icon_layer.name = "StatusIcons"
	_status_icon_layer.material = UNIT_ART_MATERIAL
	_status_icon_layer.draw.connect(_draw_status_icons)
	add_child(_status_icon_layer)
	_status_text_layer = Node2D.new()
	_status_text_layer.name = "StatusText"
	_status_text_layer.draw.connect(_draw_status_text)
	add_child(_status_text_layer)
	_sprite.frame_changed.connect(_sync_sprite)
	_sprite.animation_changed.connect(_sync_sprite)
	_sprite.animation_finished.connect(func() -> void:
		_attacking = false
		_update_animation())
	_update_animation()
	cell = start_cell
	hit_points = get_max_hit_points()
	begin_turn()
	refill_turn_resources()
	queue_redraw()


func _update_animation() -> void:
	if _sprite == null:
		return
	var state: String = _attack_state if _attacking else ("move" if is_moving else "idle")
	var previous: StringName = _sprite.animation
	var was_idle: bool = _sprite.is_playing() and previous.begins_with("idle")
	var frame: int = _sprite.frame
	var progress: float = _sprite.frame_progress
	_sprite.play(state + ("_left" if looks_left() else "_right"))
	if state == "idle":
		if not was_idle:
			# 함께 밀려난 유닛처럼 같은 순간에 대기로 돌아와도 유닛마다 다른 지점에서 시작한다.
			frame = _idle_frame
			progress = _idle_progress
		# 방향만 바꿀 때는 하던 박자를 잇는다.
		_sprite.set_frame_and_progress(frame, progress)
	_sync_sprite()


func _sync_sprite() -> void:
	if _silhouette != null and _sprite.sprite_frames.has_animation(_sprite.animation):
		_silhouette.texture = _sprite.sprite_frames.get_frame_texture(_sprite.animation, _sprite.frame)


## 히트스톱(#559): 그림 애니메이션을 멈추거나 다시 재생한다.
func set_hit_pause(paused: bool) -> void:
	if _sprite != null:
		_sprite.speed_scale = 0.0 if paused else 1.0


## 지금 그려진 프레임. 잔상이 복제한다.
func current_frame_texture() -> Texture2D:
	return _sprite.sprite_frames.get_frame_texture(_sprite.animation, _sprite.frame)


## bash가 참이고 유닛에 후려치기 그림이 있으면 그 자세로 휘두른다.
func play_attack(bash: bool = false) -> void:
	_attacking = true
	_attack_state = BASH_STATE if bash and _sprite.sprite_frames.has_animation(BASH_STATE + "_right") else "attack"
	_sprite.stop()
	_update_animation()


## 기본 공격이 여러 장인 유닛인가(SWING_FRAME_TIMES).
func has_swing() -> bool:
	return get_art_id() in SWING_FRAME_TIMES


func swing_strike_frame() -> int:
	return SWING_STRIKE_FRAMES[get_art_id()]


## 휘두르는 그림에서 from 장이 시작해 to 장이 시작할 때까지의 기본 시간(초).
func swing_time(from: int, to: int) -> float:
	var time: float = 0.0
	for frame_time: float in SWING_FRAME_TIMES[get_art_id()].slice(from, to):
		time += frame_time
	return time


## 휘두르는 그림을 frame 장의 처음으로 맞춘다. held가 참이면 그 장에서 멈춰 있는다.
func set_swing_frame(frame: int, held: bool = false) -> void:
	if not _attacking:
		return
	_sprite.play()
	_sprite.set_frame_and_progress(frame, 0.0)
	if held:
		_sprite.pause()


## 휘두른 뒤 대기로 돌아갈 때까지 남은 기본 시간(초). 휘두르는 중이 아니면 0이다.
func swing_time_left() -> float:
	if not _attacking or _attack_state == BASH_STATE or not has_swing():
		return 0.0
	var frame: int = _sprite.frame
	return swing_time(frame, frame + 1) * (1.0 - _sprite.frame_progress) + swing_time(frame + 1, SWING_FRAME_TIMES[get_art_id()].size())


## 공격 자세를 바로 푼다. 때리지 않고 끝났거나, 칼을 거두는 중에 움직일 때 부른다.
func cancel_attack() -> void:
	if _attacking:
		_attacking = false
		_update_animation()


## 지금 그림이 왼쪽을 보는지.
func looks_left() -> bool:
	return facing_left if aim_side == 0 else aim_side < 0


func face_toward(destination: Vector2) -> void:
	aim_side = 0
	if absf(destination.x - position.x) > 0.5:
		facing_left = destination.x < position.x
		queue_redraw()


## 유닛 그림 재질. 아군은 밝기 조절이 가능한 재질을 쓴다(#1003). 잔상도 같은 재질로 그린다.
func art_material() -> Material:
	return ALLY_ART_MATERIAL if is_ally else UNIT_ART_MATERIAL


## 발밑 마름모 꼭짓점(#1003). 가려진 유닛 표식(CombatMap)도 같은 모양을 쓴다.
static func foot_diamond() -> PackedVector2Array:
	return PackedVector2Array(FOOT_DIAMOND_POINTS)


## 맵 위 HP 막대와 발밑 마름모의 색(#1003).
func get_team_color() -> Color:
	return TEAM_ALLY_COLOR if is_ally else TEAM_ENEMY_COLOR


func _draw() -> void:
	_silhouette.visible = is_occluded or is_selected or is_previewed
	var edge: Color = Color("f4cf69") if is_selected else (
		Color("f2e9d8") if is_previewed else get_team_color())
	(_silhouette.material as ShaderMaterial).set_shader_parameter("outline_color", edge)
	(_silhouette.material as ShaderMaterial).set_shader_parameter("fill_alpha", 0.22 if is_occluded else 0.0)
	_silhouette.position = Vector2(0, floor_offset_y + body_offset_y) + recoil_offset + pose_offset
	_sprite.position = _silhouette.position
	var tint: Color = Color("8a939b") if is_cover_blocked else Color.WHITE
	tint.a = 0.5 if stealthed else 1.0
	_sprite.modulate = tint
	draw_set_transform(Vector2(0, floor_offset_y))
	var status_y: float = get_status_label_y()
	draw_rect(Rect2(-9, status_y + 4, 18, 4), OUTLINE_COLOR)
	var fractions: Vector2 = get_bar_fractions()
	draw_rect(Rect2(-8, status_y + 5, 16.0 * fractions.x, 2), get_team_color())
	if shield_points > 0:
		draw_rect(Rect2(-8 + 16.0 * fractions.x, status_y + 5, 16.0 * fractions.y, 2), SHIELD_COLOR)
	_redraw_status()
	var team: Color = get_team_color()
	var diamond: PackedVector2Array = foot_diamond()
	draw_colored_polygon(diamond, Color(team, FOOT_FILL_ALPHA))
	draw_polyline(diamond + PackedVector2Array([diamond[0]]), team)
	draw_set_transform(Vector2.ZERO)


## 새로 걸린 상태의 머리 위 아이콘을 잠깐 띄워 빛나게 한다. 아이콘이 점 셋 안에 숨어 있으면 점이 빛난다.
func flash_status(status_id: String) -> void:
	if not is_inside_tree() or status_id not in STATUS_ICON_ORDER:
		return
	if _status_flash_tweens.has(status_id):
		_status_flash_tweens[status_id].kill()
	var tween: Tween = create_tween()
	_status_flash_tweens[status_id] = tween
	var length: float = STATUS_FLASH_HOLD + STATUS_FLASH_DROP + STATUS_FLASH_FADE
	tween.tween_method(func(elapsed: float) -> void:
		_status_flashes[status_id] = elapsed
		_redraw_status(), 0.0, length, length)
	tween.tween_callback(func() -> void:
		_status_flashes.erase(status_id)
		_status_flash_tweens.erase(status_id)
		_redraw_status())


func is_status_flashing(status_id: String) -> bool:
	return _status_flashes.has(status_id)


func _redraw_status() -> void:
	_status_glow_layer.queue_redraw()
	_status_icon_layer.queue_redraw()
	_status_text_layer.queue_redraw()


## 칸의 상태 중 가장 늦게 걸린 것의 반짝임 경과 시간. 반짝이지 않으면 INF다.
func _slot_flash(slot: Dictionary) -> float:
	var elapsed: float = INF
	for entry: Dictionary in slot["entries"]:
		elapsed = minf(elapsed, _status_flashes.get(entry["id"], INF))
	return elapsed


## 반짝임으로 떠오른 만큼 올린 그리기 자리. 호버·팝업 배치는 움직이지 않는 원래 칸(rect)을 쓴다.
func _slot_draw_rect(slot: Dictionary) -> Rect2:
	var rect: Rect2 = slot["rect"]
	rect.position.y -= STATUS_FLASH_LIFT * clampf((STATUS_FLASH_HOLD + STATUS_FLASH_DROP - _slot_flash(slot)) / STATUS_FLASH_DROP, 0.0, 1.0)
	return rect


func _draw_status_glow() -> void:
	if _status_flashes.is_empty():
		return
	for slot: Dictionary in get_status_layout(get_status_icons()):
		var left: float = STATUS_FLASH_HOLD + STATUS_FLASH_DROP + STATUS_FLASH_FADE - _slot_flash(slot)
		if left <= 0.0:
			continue
		var size: Vector2 = STATUS_FLASH_GLOW.get_size() * 0.5
		_status_glow_layer.draw_texture_rect(STATUS_FLASH_GLOW, Rect2(_slot_draw_rect(slot).get_center() - size / 2.0, size),
			false, Color(1, 1, 1, minf(left / STATUS_FLASH_FADE, 1.0)))


func _draw_status_icons() -> void:
	for slot: Dictionary in get_status_layout(get_status_icons()):
		if not slot.has("more"):
			_status_icon_layer.draw_texture_rect(status_icon(slot["entries"][0]["id"]), _slot_draw_rect(slot), false)


## 상태 숫자의 글자 기준선. 숫자 칸의 아랫변이 HP 바(아이콘 줄 1 논리px 아래)의 윗변에 닿아 바를 가리지 않는다.
static func status_digits_y(icon: Rect2) -> float:
	return icon.end.y + 1.0 - STATUS_DIGITS_DROP


func _draw_status_more(rect: Rect2) -> void:
	var dot: Rect2 = Rect2(rect.position.x + 1.0, rect.position.y + (rect.size.y - STATUS_MORE_DOT) / 2.0, STATUS_MORE_DOT, STATUS_MORE_DOT)
	for layer: Array in [[1.0, OUTLINE_COLOR], [0.0, WEAPON_COLOR]]:
		for index: int in range(3):
			_status_text_layer.draw_rect(Rect2(dot.position + Vector2(STATUS_MORE_STEP * index, 0.0), dot.size).grow(layer[0]), layer[1])


## 화상·독 중첩 수(2 이상)는 아이콘 오른쪽 아래에, 숨은 상태가 있으면 점 셋을 그린다.
func _draw_status_text() -> void:
	for slot: Dictionary in get_status_layout(get_status_icons()):
		var rect: Rect2 = _slot_draw_rect(slot)
		if slot.has("more"):
			_draw_status_more(rect)
			continue
		var count: int = int(slot["entries"][0].get("count", 0))
		if count < 2:
			continue
		var text: String = str(count)
		var at: Vector2 = Vector2(rect.end.x - STATUS_DIGITS.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, STATUS_DIGITS_SIZE).x + 2.0, status_digits_y(rect))
		_status_text_layer.draw_string(STATUS_DIGITS, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, STATUS_DIGITS_SIZE, WEAPON_COLOR)
