class_name CombatRunTrack
extends HBoxContainer
## 막 문양과 스테이지 칸으로 지금까지 온 길을 보인다. 깬 곳은 체크, 지금(정비에서는 다음에 갈 곳)은 금색 칸과 깃발,
## 막의 마지막 칸은 그 막 보스의 얼굴이다. 뜻마다 모양이 다르다. 지금이 보스 칸이면 얼굴을 가리지 않게 깃발을 빼며,
## 그때는 앞 두 칸이 모두 체크라 색을 못 봐도 지금 자리를 알 수 있다.

const EMBLEM: String = "res://scenes/ui/art/acts/act%d.png"
const SMALL_EMBLEM: String = "res://scenes/ui/art/acts/act%d_small.png"
const ACT_COUNT: int = 3
const STAGES_PER_ACT: int = CombatActProgress.STAGES_PER_ACT
const PIXEL_ART: Material = preload("res://scenes/combat/art/pixel_art.tres")
## 막마다 보스의 그림 이름과 64px 대기 그림에서 얼굴이 있는 자리(작은 칸, 큰 칸).
const BOSSES: Array[Dictionary] = [
	{"art": "scrap_robot_1000", "small": Vector2i(19, 20), "large": Vector2i(15, 17)},
	{"art": "scrap_robot_2000", "small": Vector2i(19, 7), "large": Vector2i(15, 4)},
	{"art": "scrap_robot_3000", "small": Vector2i(17, 3), "large": Vector2i(13, 0)},
]
const BOSS_FRAME: String = "res://scenes/combat/art/units/%s/idle/left/000.png"
const LINE_COLOR: Color = Color("3a4354")
const PASSED_COLOR: Color = Color("9aa3b2")
const MARK_COLOR: Color = Color("b4bcc8")
const MARK_OUTLINE: Color = Color("090b0e")
const DOT_COLOR: Color = Color("525e75")
const POLE_COLOR: Color = Color("f2e9d8")
const FLAG_COLOR: Color = CombatUnit.TEAM_ALLY_COLOR
const TEXT_COLOR: Color = Color("f2e9d8")
const GOLD_COLOR: Color = Color("e5a952")
## 지금 있지 않은 막의 이름. 지금 막보다 작고 흐리지만 읽힌다.
const OTHER_NAME_COLOR: Color = Color("9aa3b2")
## 아직 가지 않은 막의 문양과 보스, 이미 깬 보스에 곱하는 색.
const AHEAD_EMBLEM_TINT: Color = Color("8a939b")
const AHEAD_BOSS_TINT: Color = Color("9999a6")
const CLEARED_BOSS_TINT: Color = Color("595959")
const CHECK: Array[String] = ["......##", ".....###", "#...###.", "##.###..", "#####...", ".###....", "..#....."]
const FLAG: Array[String] = ["|##.....", "|####...", "|######.", "|####...", "|##.....", "|.......", "|.......", "|......."]


## 스테이지 하나. 칸의 틀은 공용 `slot*` 그림이다.
class StageCell extends Panel:
	enum State { CLEARED, NOW, AHEAD }
	const FRAMES: Array[String] = ["slot", "slot_gold", "slot_idle"]
	const FRAME_WIDTH: float = 2.0
	var state: State
	var face: TextureRect
	var mark: Control = Control.new()

	func _init(cell_state: State, side: float, boss_act: int, large: bool) -> void:
		state = cell_state
		custom_minimum_size = Vector2(side, side)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_theme_stylebox_override("panel", UiFrames.box(FRAMES[state]))
		if boss_act > 0:
			face = TextureRect.new()
			face.texture = _boss_face(boss_act, large, (side - FRAME_WIDTH * 2.0) * 2.0)
			face.material = PIXEL_ART
			face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			face.mouse_filter = Control.MOUSE_FILTER_IGNORE
			face.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, int(FRAME_WIDTH))
			face.self_modulate = [CLEARED_BOSS_TINT, Color.WHITE, AHEAD_BOSS_TINT][state]
			add_child(face)
		mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
		mark.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		mark.draw.connect(_draw_mark)
		add_child(mark)

	static func _boss_face(act: int, large: bool, side: float) -> AtlasTexture:
		var boss: Dictionary = BOSSES[act - 1]
		var atlas: AtlasTexture = AtlasTexture.new()
		atlas.atlas = load(BOSS_FRAME % boss["art"]) as Texture2D
		atlas.region = Rect2(Vector2(boss["large" if large else "small"] as Vector2i), Vector2(side, side))
		return atlas

	func _draw_mark() -> void:
		var middle: Vector2 = (mark.size / 2.0).floor()
		match state:
			State.CLEARED:
				if face != null:
					for side: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
						_dots(CHECK, middle - Vector2(4, 3) + side, {"#": MARK_OUTLINE})
				_dots(CHECK, middle - Vector2(4, 3), {"#": MARK_COLOR})
			State.NOW when face == null:
				_dots(FLAG, middle - Vector2(3, 4), {"|": POLE_COLOR, "#": FLAG_COLOR})
			State.AHEAD when face == null:
				var side: float = 3.0 if int(size.x) % 2 == 1 else 2.0
				mark.draw_rect(Rect2(middle - Vector2.ONE, Vector2(side, side)), DOT_COLOR)

	func _dots(rows: Array[String], at: Vector2, colors: Dictionary[String, Color]) -> void:
		for y: int in range(rows.size()):
			for x: int in range(rows[y].length()):
				if colors.has(rows[y][x]):
					mark.draw_rect(Rect2(at + Vector2(x, y), Vector2.ONE), colors[rows[y][x]])


## 정비와 막 시작 화면은 큰 칸, 전투 중에는 작은 칸이다.
var large: bool = false
var _shown: Array = []


func _init(large_cells: bool = false) -> void:
	name = "RunTrack"
	large = large_cells
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation", 0)


## acts에 든 막을 차례로 보인다. now는 1막 첫 스테이지를 0으로 센 지금 자리다. 9면 모두 깼다.
## 문양만으로는 몇 막인지 모르므로 막마다 이름을 붙이고, 지금 있는 막만 크고 밝게 쓴다. with_title이 꺼지면 문양과 이름 없이 칸만 보인다.
func show_acts(acts: Array[int], now: int, with_title: bool = true) -> void:
	var next: Array = [acts.duplicate(), now, with_title, TranslationServer.get_locale()]
	if next == _shown:
		return
	_shown = next
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()
	for act: int in acts:
		var first: int = (act - 1) * STAGES_PER_ACT
		if act != acts[0]:
			_gap(3.0)
			_link(8.0, now >= first)
			_gap(3.0)
		if with_title:
			_emblem(act, now >= first)
			_gap(2.0)
			_title(act, act == named_act(acts, now))
			_gap(3.0)
		for index: int in range(first, first + STAGES_PER_ACT):
			if index > first:
				_link(3.0, index <= now)
			_cell(act, index, now)


## 지금 있는 막. 보인 막을 모두 깼으면 그 가운데 마지막 막이다.
static func named_act(acts: Array[int], now: int) -> int:
	return clampi(now / STAGES_PER_ACT + 1, acts[0], acts[-1])


func cells() -> Array[StageCell]:
	var result: Array[StageCell] = []
	result.assign(get_children().filter(func(child: Node) -> bool: return child is StageCell))
	return result


func _cell(act: int, index: int, now: int) -> void:
	var boss: bool = (index + 1) % STAGES_PER_ACT == 0
	var state: StageCell.State = StageCell.State.NOW
	if index != now:
		state = StageCell.State.CLEARED if index < now else StageCell.State.AHEAD
	var side: float = 22.0 if boss else 18.0
	if not large:
		side = 15.0 if boss or index == now else 13.0
	add_child(StageCell.new(state, side, act if boss else 0, large))


func _emblem(act: int, reached: bool) -> void:
	var emblem: TextureRect = TextureRect.new()
	emblem.name = "Emblem%d" % act
	emblem.texture = load((EMBLEM if large else SMALL_EMBLEM) % act) as Texture2D
	emblem.material = PIXEL_ART
	emblem.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	emblem.custom_minimum_size = emblem.texture.get_size() / 2.0
	emblem.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	emblem.mouse_filter = Control.MOUSE_FILTER_IGNORE
	emblem.self_modulate = Color.WHITE if reached else AHEAD_EMBLEM_TINT
	add_child(emblem)


func _title(act: int, current: bool) -> void:
	var title: Label = Label.new()
	title.name = "ActName" if current else "OtherActName%d" % act
	title.text = tr("%d막") % act
	if not current:
		title.add_theme_color_override("font_color", OTHER_NAME_COLOR)
	elif large:
		UiType.as_subject(title, GOLD_COLOR)
	else:
		title.add_theme_color_override("font_color", TEXT_COLOR)
	title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(title)


func _link(length: float, passed: bool) -> void:
	var link: ColorRect = ColorRect.new()
	link.color = PASSED_COLOR if passed else LINE_COLOR
	link.custom_minimum_size = Vector2(length, 2.0)
	link.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	link.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(link)


func _gap(length: float) -> void:
	var gap: Control = Control.new()
	gap.custom_minimum_size.x = length
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(gap)
