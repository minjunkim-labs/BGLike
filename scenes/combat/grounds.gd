class_name CombatGrounds
extends RefCounted
## 전투 장판(불·독안개·기름·물·개미지옥·모래폭풍), 속성 반응·나무 불탐·저장/검증을 함께 관리한다.

## 기름 장판과 던지는 병의 장판이 남는 턴(시전자 턴)과 미끌거림 DC(장판 정의의 고정값).
const TURNS: int = 3
const SLIP_DC: int = 4
## 마법사가 집중으로 유지하는 3×3 모래 장판. 시전자에게는 듣지 않고, 집중이 끝나면 바로 사라진다.
const SAND_KINDS: Array[String] = ["antlion", "sandstorm"]
## 독 제거의 고정 DC (능력치 기획서 8장). 부여한 독이 이 값을 보존한다.
const POISON_DC: int = CombatStatusClock.POISON_DC
## 속성 반응표. 바깥 키는 동작의 속성, 안 키는 닿은 장판 종류, 값은 반응이다. 빈 값은 반응 없음이다.
const REACTIONS: Dictionary = {
	"fire": {"oil": "ignite"},
	"water": {"oil": "remove", "burn": "remove"},
}


class Ground extends RefCounted:
	const POISON_DC: int = CombatStatusClock.POISON_DC
	var source: CombatUnit
	var cell: Vector2i
	var kind: String
	var turns_left: int
	var dc: int
	## 독안개가 거는 독이 저절로 사라지기까지의 턴. 0이면 기간이 없다(독안개 거미). 독안개 병은 3이다.
	var poison_turns: int = 0
	var entered: Array[CombatUnit] = []

	## fog와 antlion은 시전 때 기록한 save_dc를 쓴다. 시전마다 칸 하나에 기록 하나를 둔다.
	## 모래 장판은 시전자의 집중이 지속을 정하므로 turns_left를 1로 두고 줄이지 않는다. 남은 턴은 turns()로 읽는다.
	func _init(caster: CombatUnit, position: Vector2i, effect: String, save_dc: int = 0) -> void:
		source = caster
		cell = position
		kind = effect
		turns_left = {"burn": 2, "oil": CombatGrounds.TURNS, "water": CombatGrounds.TURNS, "antlion": 1, "sandstorm": 1}.get(kind, 4)
		dc = {"fog": save_dc, "oil": CombatGrounds.SLIP_DC, "antlion": save_dc}.get(kind, 0)

	func turns() -> int:
		return source.concentration_left(kind) if kind in CombatGrounds.SAND_KINDS else turns_left


var _entries: Array[Ground] = []
## 이번 전투에서 탄 나무 칸. 전투를 다시 열면 비고 저장에 들어간다.
var burned_trees: Array[Vector2i] = []
var _resolution: CombatResolution
var _status_clock: CombatStatusClock


static func reaction(attribute: String, ground_kind: String) -> String:
	return REACTIONS.get(attribute, {}).get(ground_kind, "")


## 중심을 가운데로 한 3×3 9칸. 맵과 막힌 칸은 호출자가 거른다.
static func square_cells(center: Vector2i) -> Array[Vector2i]:
	var cells: Array[Vector2i] = [center]
	cells.append_array(CombatGrid.surrounding_cells(center))
	return cells


## start에서 상하좌우로 이어진 기름 칸 전체. start가 기름 칸이 아니면 비어 있다.
static func connected(start: Vector2i, oil_cells: Array[Vector2i]) -> Array[Vector2i]:
	var found: Array[Vector2i] = []
	if start not in oil_cells:
		return found
	var frontier: Array[Vector2i] = [start]
	found.append(start)
	while not frontier.is_empty():
		var here: Vector2i = frontier.pop_back()
		for offset: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			var next: Vector2i = here + offset
			if next in oil_cells and next not in found:
				found.append(next)
				frontier.append(next)
	return found


func bind(resolution: CombatResolution, status_clock: CombatStatusClock) -> void:
	_resolution = resolution
	_status_clock = status_clock


func clear() -> void:
	_entries.clear()
	burned_trees.clear()
	_sync_antlion()
	_sync_water()


func all() -> Array[Ground]:
	return _entries.duplicate()


## 테스트나 통제 fixture에서 장판 항목을 직접 추가한다.
func add(source: CombatUnit, cell: Vector2i, kind: String, save_dc: int = 0) -> Ground:
	var ground: Ground = Ground.new(source, cell, kind, save_dc)
	_entries.append(ground)
	_sync_water()
	return ground


## 특정 종류의 장판을 모두 지운다.
func remove_kind(kind: String) -> void:
	_entries.assign(_entries.filter(func(ground: Ground) -> bool: return ground.kind != kind))
	_sync_water()


func save_state(units: Array[CombatUnit]) -> Dictionary:
	var saved_grounds: Array = []
	for ground: Ground in _entries:
		saved_grounds.append([units.find(ground.source), ground.cell, ground.kind, ground.turns_left,
			ground.entered.map(func(unit: CombatUnit) -> int: return units.find(unit)), ground.dc, ground.poison_turns])
	return {"grounds": saved_grounds, "burned_trees": burned_trees.duplicate()}


func load_state(data: Dictionary, units: Array[CombatUnit], grid: CombatGrid) -> void:
	load_entries(data.grounds, units)
	burned_trees.clear()
	for saved: Vector2i in data.burned_trees:
		if grid.burn_tree(saved):
			burned_trees.append(saved)


## 탄 나무는 그대로 두고 장판만 save_state()의 `grounds`로 되돌린다.
func load_entries(saved_grounds: Array, units: Array[CombatUnit]) -> void:
	_entries.clear()
	for saved: Array in saved_grounds:
		var ground: Ground = Ground.new(units[saved[0]], saved[1], saved[2])
		ground.turns_left = saved[3]
		ground.dc = saved[5]
		ground.poison_turns = saved[6]
		for index: int in saved[4]:
			ground.entered.append(units[index])
		_entries.append(ground)
	_sync_antlion()
	_sync_water()


static func is_valid_state(data: Variant, count: int, map_size: Vector2i, tree_cells: Array[Vector2i] = []) -> bool:
	var area: Rect2i = Rect2i(Vector2i.ZERO, map_size)
	if not (data is Dictionary and data.get("grounds") is Array and data.grounds.size() <= area.get_area() * 3
			and data.get("burned_trees") is Array and data.burned_trees.size() <= tree_cells.size()):
		return false
	var burned: Array = data.burned_trees
	if not burned.all(func(saved: Variant) -> bool:
			return saved is Vector2i and saved in tree_cells and burned.count(saved) == 1):
		return false
	var unit_index: Callable = func(index: Variant) -> bool: return index is int and index >= 0 and index < count
	return data.grounds.all(func(saved: Variant) -> bool:
		return (saved is Array and saved.size() == 7 and unit_index.call(saved[0])
			and saved[1] is Vector2i and area.has_point(saved[1]) and saved[2] in ["burn", "fog", "oil", "water", "antlion", "sandstorm"]
			and saved[3] is int and saved[3] >= 1 and saved[3] <= 4
			and saved[4] is Array and saved[4].size() <= count and saved[4].all(unit_index)
			and saved[5] is int and saved[5] >= 0 and saved[5] <= CombatUnit.SAVED_INT_LIMIT
			and saved[6] is int and saved[6] in ([0, CombatActionRules.BOTTLE_POISON_TURNS] if saved[2] == "fog" else [0])
			and (saved[3] <= TURNS or saved[6] == 0)
			and (saved[5] == 0 and saved[3] <= 2 if saved[2] == "burn"
				else saved[5] == 0 and saved[3] <= TURNS and saved[4].is_empty() if saved[2] == "water"
				else saved[5] == 0 if saved[2] == "sandstorm" else saved[5] > 0)
			and (saved[5] == SLIP_DC and saved[3] <= TURNS if saved[2] == "oil" else true)
			and (saved[3] == 1 and saved[4].is_empty() if saved[2] in SAND_KINDS else true)
			and (saved[5] > CombatActionRules.ANTLION_BASE_DC
				and saved[5] <= CombatActionRules.ANTLION_BASE_DC + CombatChecks.DIE_SIDES.size() if saved[2] == "antlion" else true)))


func oil_at(cell: Vector2i) -> Ground:
	return _ground_at(cell, "oil")


func _ground_at(cell: Vector2i, kind: String) -> Ground:
	for ground: Ground in _entries:
		if ground.kind == kind and ground.cell == cell:
			return ground
	return null


func _oil_cells() -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for ground: Ground in _entries:
		if ground.kind == "oil" and ground.cell not in cells:
			cells.append(ground.cell)
	return cells


## 기름과 물병의 물을 깔 수 있는 칸: 맵 안의 바닥, 벽·박스·바위 아님, 중심과 높이 차 1 이하. 물 칸도 된다.
func oil_site_ok(center: Vector2i, cell: Vector2i) -> bool:
	var grid: CombatGrid = _resolution.grid
	return (grid.is_floor(cell) and not grid.is_blocked(cell)
		and absi(grid.height_at(center) - grid.height_at(cell)) <= 1)


## 목표 칸 center에 던졌을 때 실제로 기름이나 물이 깔리는 칸. 생성과 미리보기가 함께 쓴다.
## 중심이 박스·바위 칸이어도 고를 수 있고, 그 칸만 빠진 나머지가 깔린다. 중심이 고를 수 없는 칸이면 비어 있다.
func oil_sites(center: Vector2i) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	var grid: CombatGrid = _resolution.grid
	if not grid.is_aimable(center):
		return cells
	for cell: Vector2i in square_cells(center):
		if oil_site_ok(center, cell):
			cells.append(cell)
	return cells


## 중심의 3×3칸에 기름 장판을 깐다. 같은 칸은 하나이고 다시 깔면 기간만 3으로 갱신한다(원 시전자 유지).
## 시전자가 쓰러져도 남는다. 칸 위의 유닛에게는 즉시 효과가 없다.
func create_oil(source: CombatUnit, center: Vector2i) -> bool:
	var sites: Array[Vector2i] = oil_sites(center)
	var units: Array[CombatUnit] = _resolution.units
	if not is_instance_valid(source) or source not in units or source.hit_points <= 0 or sites.is_empty():
		return false
	var placed: Array[Vector2i] = []
	for cell: Vector2i in sites:
		var existing: Ground = oil_at(cell)
		if existing != null:
			existing.turns_left = TURNS
		else:
			_entries.append(Ground.new(source, cell, "oil"))
		placed.append(cell)
	_resolution.logged.emit(tr("%s 기름 장판: %d칸") % [source.get_display_name(), placed.size()])
	# 불 장판 칸에 기름이 생겨도 닿은 것으로 본다(전투 설계 6장). 점화된 기름 칸에는 물 칸을 빼고 새 불 장판이 남는다.
	for ground: Ground in _entries.duplicate():
		if ground.kind == "burn" and ground.cell in placed and oil_at(ground.cell) != null:
			_entries.erase(ground)
			var alive: bool = is_instance_valid(ground.source) and ground.source in units and ground.source.hit_points > 0
			ignite(ground.cell, ground.source if alive else source)
	_resolution.changed.emit()
	return true


## 물병(#1229): 중심의 3×3칸에서 기름과 불 장판을 지우고, 바닥을 3턴 동안 물 칸으로 바꾼 뒤 그 위 유닛의 화상을 푼다. 독안개와 개미지옥은 그대로 남는다.
## 맵의 물 칸은 이미 물이라 장판만 지운다. 병으로 만든 물 칸에 다시 부으면 기간만 3으로 갱신한다(원 시전자 유지).
func pour_water(source: CombatUnit, center: Vector2i) -> bool:
	var sites: Array[Vector2i] = oil_sites(center)
	var units: Array[CombatUnit] = _resolution.units
	if not is_instance_valid(source) or source not in units or source.hit_points <= 0 or sites.is_empty():
		return false
	_entries.assign(_entries.filter(func(ground: Ground) -> bool:
		return ground.cell not in sites or reaction("water", ground.kind) != "remove"))
	for cell: Vector2i in sites:
		var existing: Ground = _ground_at(cell, "water")
		if existing != null:
			existing.turns_left = TURNS
		elif cell not in _resolution.grid.water_cells:
			_entries.append(Ground.new(source, cell, "water"))
	_sync_water()
	var start_revision: int = _resolution.revision
	_resolution.logged.emit(tr("%s 물 칸: %d칸") % [source.get_display_name(), sites.size()])
	for unit: CombatUnit in units.duplicate():
		if start_revision != _resolution.revision:
			return true
		if unit.hit_points > 0 and unit.cell in sites:
			_status_clock.clear_burn_in_water(unit)
	if start_revision == _resolution.revision:
		_resolution.changed.emit()
	return true


func create_ground(source: CombatUnit, cell: Vector2i, kind: String) -> bool:
	# 불이 기름 칸에 닿으면 점화하고 불탄 기름 칸(물 칸 제외)에 불 장판을 남긴다.
	if not _can_burn(source, cell, kind):
		return false
	if oil_at(cell) != null:
		return ignite(cell, source)
	_lay_fire(source, [cell])
	return true


func _can_burn(source: CombatUnit, cell: Vector2i, kind: String) -> bool:
	var grid: CombatGrid = _resolution.grid
	var units: Array[CombatUnit] = _resolution.units
	# 물 칸에는 불 장판이 생기지 않는다(환경요소 6장). 기름 점화로 깔면 칸마다 이 검사를 지나 물 칸만 빠진다.
	return (is_instance_valid(source) and source in units and source.hit_points > 0
		and kind == "burn" and grid.is_floor(cell) and not grid.is_blocked(cell)
		and not grid.is_water(cell))


## 칸들에 불 장판을 깐다. 이미 불 장판인 칸은 기간만 2로 갱신한다(원 시전자 유지). 점화는 자기 줄에 칸 수를 적으므로 announce를 끈다.
func _lay_fire(source: CombatUnit, cells: Array[Vector2i], announce: bool = true) -> void:
	for cell: Vector2i in cells:
		var refreshed: bool = false
		for ground: Ground in _entries:
			if ground.cell == cell and ground.kind == "burn":
				ground.turns_left = 2
				refreshed = true
				break
		if not refreshed:
			_entries.append(Ground.new(source, cell, "burn"))
	if announce:
		_resolution.logged.emit(tr("%s 불 장판: %d칸") % [source.get_display_name(), cells.size()])
	_resolution.changed.emit()


## 속성 동작이 칸에 닿았을 때 반응표(REACTIONS)를 적용한다. 화염은 기름을 점화하고, 물은 닿은 칸의 기름과 불 장판을 지운다.
func touch_attribute(cell: Vector2i, attribute: String, source: CombatUnit) -> bool:
	var grid: CombatGrid = _resolution.grid
	if attribute == "fire" and grid.burn_tree(cell):
		burned_trees.append(cell)
		_resolution.logged.emit(tr("나무가 불탐"))
		_resolution.changed.emit()
		return true
	var removed: bool = false
	for ground: Ground in _entries.duplicate():
		if ground.cell != cell:
			continue
		match reaction(attribute, ground.kind):
			"ignite":
				return ignite(cell, source)
			"remove":
				_entries.erase(ground)
				removed = true
	if removed:
		_resolution.logged.emit(tr("물: 바닥의 기름과 불 제거"))
		_resolution.changed.emit()
	return removed


## 화염이 기름 칸에 닿았다: 이어진 기름 칸 전체가 타고, 그 칸 위의 모든 살아 있는 유닛(점화한 유닛 포함)이 화상 2중첩을 받는다.
## 그 화상은 불이 꺼질 때까지 상한도 높다. 물 칸 위의 유닛은 화상을 받지 않는다(CombatStatusClock.apply_burn).
func ignite(cell: Vector2i, igniter: CombatUnit) -> bool:
	var units: Array[CombatUnit] = _resolution.units
	if (not is_instance_valid(igniter) or igniter not in units or igniter.hit_points <= 0 or _resolution.is_over()
		or oil_at(cell) == null):
		return false
	var start_revision: int = _resolution.revision
	var burned: Array[Vector2i] = connected(cell, _oil_cells())
	for ground: Ground in _entries.duplicate():
		if ground.kind == "oil" and ground.cell in burned:
			_entries.erase(ground)
	# 기름이 바로 사라지고 불이 남는 한 사건이라 한 줄로 적는다. 물 칸은 불이 남지 않아 두 수가 다를 수 있다.
	var fire: Array[Vector2i] = burned.filter(func(each: Vector2i) -> bool: return _can_burn(igniter, each, "burn"))
	_resolution.logged.emit(tr("%s 점화: 기름 %d칸 → 불 %d칸") % [igniter.get_display_name(), burned.size(), fire.size()])
	if start_revision != _resolution.revision or _resolution.is_over():
		return true
	_resolution.oil_ignited.emit(burned)
	for unit: CombatUnit in units.duplicate():
		if start_revision != _resolution.revision or _resolution.is_over():
			return true
		if (unit.hit_points > 0 and unit.cell in burned
				and _status_clock.apply_burn(unit, CombatActionRules.OIL_BURN_STACKS, CombatActionRules.OIL_BURN_LIMIT)):
			_resolution.logged.emit(tr("%s 점화: 화상 %d중첩") % [unit.get_display_name(), CombatActionRules.OIL_BURN_STACKS])
	if start_revision != _resolution.revision or _resolution.is_over():
		return true
	if not fire.is_empty():
		_lay_fire(igniter, fire, false)
	if start_revision == _resolution.revision:
		_resolution.changed.emit()
	return true


## 기름 칸을 떠나기 직전에 미끌거림을 굴린다. 참이면 제자리를 지켜 계속 이동할 수 있고, 거짓이면 넘어져 멈춘다.
func try_leave_oil(unit: CombatUnit) -> bool:
	if oil_at(unit.cell) == null or unit.oil_slipped:
		return true
	return _slip_roll(unit)


## 기름 칸에 들어가거나 기름 칸에 강제로 착지한 유닛의 미끌거림. 턴마다 기름 장판 전체에 대해 한 번이다.
func enter_oil(unit: CombatUnit) -> void:
	if (not is_instance_valid(unit) or unit.hit_points <= 0 or _resolution.is_over() or unit.oil_slipped
		or oil_at(unit.cell) == null):
		return
	_slip_roll(unit)


## 솜씨 내성굴림(DC 4). 실패하면 넘어진다. 보스는 면역이다. 굴림은 성공과 무관하게 이번 턴의 기름 1회로 쓴다. 참이면 제자리를 지킨 것이다.
func _slip_roll(unit: CombatUnit) -> bool:
	if unit.is_slip_immune():
		return true  # 굴림 없이 제자리를 지킨다.
	var ability: CombatUnit.Ability = CombatUnit.Ability.FINESSE
	_status_clock.mark_oil_slipped(unit)
	var saved: CombatChecks.RollResult = _resolution.perform_background_save(unit, ability, SLIP_DC)
	_resolution.log_save(unit, tr("기름 장판 솜씨 내성굴림"), ability, saved, SLIP_DC, CombatActionRules.save_factors(unit, ability))
	if saved.success:
		return true
	_status_clock.apply_fallen(unit)
	return false


## 유닛이 선 칸이 그 유닛에게 거는 것의 이름. 면역인 것은 빼고, 모래 장판은 sand_entries()가 맡는다. 유닛 정보의 상태 칸이 보인다(CombatStatusClock.status_entries).
func effects_on(unit: CombatUnit) -> Array[String]:
	var found: Array[String] = []
	for ground: Ground in _entries:
		var ignored: bool = (unit.is_poison_immune() if ground.kind == "fog"
			else unit.is_slip_immune() if ground.kind == "oil" else ground.kind in SAND_KINDS)
		if ground.cell == unit.cell and not ignored and ground.kind not in found:
			found.append(ground.kind)
	if unit.cell in _resolution.grid.water_cells and "water" not in found:
		found.append("water")
	return found


## 유닛이 선 모래 장판이 그 유닛에게 거는 것의 상태 항목. 깐 마법사는 자기 것에 영향을 받지 않는다.
func sand_entries(unit: CombatUnit) -> Array[Dictionary]:
	var entries: Array[Dictionary] = []
	if antlion_holds(unit):
		entries.append(CombatStatusClock.antlion_entry(antlion_dc_at(unit)))
	for ground: Ground in _entries:
		if ground.kind == "sandstorm" and ground.cell == unit.cell and ground.source != unit:
			entries.append(CombatStatusClock.sandstorm_entry(CombatActionRules.sandstorm_damage_range(ground.source)))
			break
	return entries


## 유닛 칸의 장판 효과. slip이 거짓이면 들어가도 기름 미끌거림을 굴리지 않는다(바위 썰매).
func apply_to_unit(unit: CombatUnit, entering: bool, slip: bool = true) -> void:
	var start_revision: int = _resolution.revision
	if entering and slip:
		enter_oil(unit)
	if not _resolution.is_same_combat(unit, start_revision):
		return
	var fog_applied: bool = false
	for ground: Ground in _entries.duplicate():
		if not _resolution.is_same_combat(unit, start_revision) or unit.hit_points <= 0 or _resolution.is_over():
			break
		if ground not in _entries or ground.cell != unit.cell:
			continue
		if ground.kind == "fog":
			if not fog_applied:
				fog_applied = true
				apply_fog(unit, entering)
			continue
		if ground.kind == "sandstorm":
			# 안에서 턴을 시작한 유닛만 맞는다. 지나가거나 밀려 들어온 것으로는 맞지 않는다.
			if not entering and ground.source != unit:
				_resolution.deal_damage(ground.source, unit, "sandstorm", false)
			continue
		if ground.kind != "burn" or not is_instance_valid(ground.source):
			continue
		if entering:
			if unit in ground.entered:
				continue
			ground.entered.append(unit)
		if _status_clock.apply_burn(unit):
			_resolution.logged.emit(tr("%s %s 장판: %s 부여") % [unit.get_display_name(), tr("불"), tr("화상")])


## 독안개 칸의 건강 내성굴림. 칸 단위로 한 번 굴리고 그 칸의 모든 독안개 기록에 진입을 남긴다.
## 시전자가 쓰러졌어도 장판은 남으므로 시전자의 생사를 보지 않는다. DC는 칸에서 가장 먼저 시전한 기록을 쓴다.
func apply_fog(unit: CombatUnit, entering: bool) -> void:
	var fogs: Array[Ground] = _enter_fog(unit, entering)
	if not fogs.is_empty():
		_apply_fog_save(unit, fogs, _resolution.perform_background_save(unit, CombatUnit.Ability.HEALTH, fogs[0].dc))


## 유닛이 이번에 내성굴림할 독안개 기록. 진입을 남기며, 굴리지 않으면 비어 있다.
func _enter_fog(unit: CombatUnit, entering: bool) -> Array[Ground]:
	var fogs: Array[Ground] = []
	if not is_instance_valid(unit) or unit.hit_points <= 0 or _resolution.is_over() or unit.is_poison_immune():
		return fogs
	for ground: Ground in _entries:
		if ground.kind == "fog" and ground.cell == unit.cell:
			fogs.append(ground)
	if entering and fogs.all(func(ground: Ground) -> bool: return unit in ground.entered):
		fogs.clear()
	for ground: Ground in fogs:
		if unit not in ground.entered:
			ground.entered.append(unit)
	return fogs


func _apply_fog_save(unit: CombatUnit, fogs: Array[Ground], saved: CombatChecks.RollResult) -> void:
	var start_revision: int = _resolution.revision
	_resolution.log_save(unit, tr("독안개 건강 내성굴림"), CombatUnit.Ability.HEALTH, saved, fogs[0].dc,
		CombatActionRules.save_factors(unit, CombatUnit.Ability.HEALTH))
	if not _resolution.is_same_combat(unit, start_revision) or saved.success or unit.get_status_count("poison") >= CombatStatusClock.POISON_LIMIT:
		return
	# 독은 시전자가 쓰러져도 남는다. 기간은 굴린 독안개를 따르고(poison_turns), 제거 DC는 고정 4다.
	_status_clock.apply_fog_poison(fogs[0].source, unit, POISON_DC, fogs[0].poison_turns)


## 독안개를 영역에 깔고 시전 순간 영역 안의 유닛이 바로 내성굴림을 한다(진입 1회로 소비).
## turns와 poison_turns는 독안개와 그 독의 기간이다. 독안개 거미의 것은 4턴이고 독에 기간이 없다.
func place_fog(caster: CombatUnit, cell: Vector2i, area: Array[Vector2i], dc: int, turns: int = 4, poison_turns: int = 0) -> void:
	for area_cell: Vector2i in area:
		var fog: Ground = Ground.new(caster, area_cell, "fog", dc)
		fog.turns_left = turns
		fog.poison_turns = poison_turns
		_entries.append(fog)
	var start_revision: int = _resolution.revision
	_resolution.logged.emit(tr("%s 독안개 시전: 내성 %d 이상") % [caster.get_display_name(), dc])
	if start_revision != _resolution.revision:
		return
	# 이미 다른 독안개가 깔린 칸은 먼저 깔린 것의 DC로 굴리므로, DC가 같은 유닛끼리 한 번에 굴린다.
	var entered: Dictionary[CombatUnit, Array] = {}
	var by_dc: Dictionary[int, Array] = {}
	for unit: CombatUnit in _resolution.units:
		var fogs: Array[Ground] = _enter_fog(unit, true) if unit.cell in area else ([] as Array[Ground])
		if not fogs.is_empty():
			entered[unit] = fogs
			by_dc.get_or_add(fogs[0].dc, []).append(unit)
	var saves: Dictionary[CombatUnit, CombatChecks.RollResult] = {}
	for fog_dc: int in by_dc:
		if start_revision != _resolution.revision:
			return
		var together: Array[CombatUnit] = []
		together.assign(by_dc[fog_dc])
		saves.merge(_resolution.perform_background_saves(together, CombatUnit.Ability.HEALTH, fog_dc))
	for unit: CombatUnit in saves:
		if start_revision != _resolution.revision or _resolution.is_over():
			break
		_apply_fog_save(unit, entered[unit], saves[unit])
	if start_revision == _resolution.revision:
		_resolution.changed.emit()


func clear_entered_for(unit: CombatUnit) -> void:
	for ground: Ground in _entries:
		ground.entered.erase(unit)


## 불·독안개·기름·물 장판은 시전자가 쓰러졌어도 시계 슬롯으로 기간을 줄인다.
## 함께 사라진 칸은 종류마다 로그 한 줄로 모은다.
func tick_persistent(caster: CombatUnit) -> void:
	var expired: Dictionary[String, int] = {}
	for ground: Ground in _entries.duplicate():
		if ground.kind in ["burn", "fog", "oil", "water"] and ground.source == caster:
			ground.turns_left -= 1
			if ground.turns_left == 0:
				_entries.erase(ground)
				expired[ground.kind] = expired.get(ground.kind, 0) + 1
	_sync_water()
	for kind: String in expired:
		var kind_name: String = {"burn": tr("불 장판"), "fog": tr("독안개"), "oil": tr("기름 장판"), "water": tr("물 칸")}[kind]
		_resolution.logged.emit(tr("%s %s 종료: %d칸") % [caster.get_display_name(), kind_name, expired[kind]])


func has_persistent_for(caster: CombatUnit) -> bool:
	return _entries.any(func(ground: Ground) -> bool: return ground.kind in ["burn", "fog", "oil", "water"] and ground.source == caster)


## 시전자가 전투 불능이 되면 진입 기록을 지운다. 불·독안개·기름·물 장판은 시계 슬롯으로 유지한다.
func on_caster_incapacitated(target: CombatUnit) -> void:
	for ground: Ground in _entries:
		ground.entered.erase(target)


## 이동 경로 탐색 시 actor가 피해야 할 장판 칸 목록. 독 면역은 불·기름만 피한다. 물 칸은 막지 않는다.
func hazard_cells_for(actor: CombatUnit) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for ground: Ground in _entries:
		if ground.kind == "water" or actor.is_poison_immune() and ground.kind == "fog":
			continue
		if ground.cell not in cells:
			cells.append(ground.cell)
	return cells


## 걷기 경로(출발 칸 제외)에서 미끌거림을 굴리게 되면 그 DC 안내. 굴림은 턴마다 한 번이라 안내도 한 줄이다.
func slip_note(unit: CombatUnit, path: Array[Vector2i]) -> String:
	if not is_instance_valid(unit) or unit.is_slip_immune() or path.is_empty() or unit.oil_slipped:
		return ""
	var leaving: bool = oil_at(unit.cell) != null
	if not leaving and not path.any(func(cell: Vector2i) -> bool: return oil_at(cell) != null):
		return ""
	return tr("기름 장판: 솜씨 내성 %d 이상") % SLIP_DC


## 칸에 깔린 장판마다 하는 일과 남은 턴.
func place_tips(cell: Vector2i) -> PackedStringArray:
	var left: Dictionary[String, int] = {}
	for ground: Ground in _entries:
		if ground.cell == cell:
			left[ground.kind] = maxi(ground.turns(), left.get(ground.kind, 0))
	var tips: PackedStringArray = []
	for kind: String in left:
		# 남은 턴은 이름 옆에 둔다. 효과 옆에 두면 걸린 상태가 그만큼 가는 것으로 읽힌다.
		var turns: String = " · " + tr("%d턴 지속") % left[kind] + "\n"
		match kind:
			"burn":
				tips.append(tr("불 장판") + turns + tr("진입, 안에서 턴 시작: 화상 1중첩"))
			"fog":
				tips.append(tr("독안개") + turns + tr("진입, 안에서 턴 시작: 건강 내성\n실패 시 독 1중첩"))
			"oil":
				tips.append(tr("기름 장판") + turns + tr("진입, 이탈: 솜씨 내성 %d 이상\n실패 시 넘어짐") % SLIP_DC)
			"water":
				tips.append(tr("물 칸") + turns + tr("명중굴림 불리 · 화상 해제"))
			"antlion":
				tips.append(tr("개미지옥") + turns + tr("명중굴림 불리 · 이동력 절반"))
			"sandstorm":
				var damage: Vector2i = CombatActionRules.sandstorm_damage_range(_source_at(cell, kind))
				tips.append(tr("모래폭풍") + turns + tr("안에서 턴을 시작한 유닛: 피해 %d~%d") % [damage.x, damage.y])
	return tips


## place_tips()의 장판을 자세히 볼 때 더 보이는 줄.
func place_details(cell: Vector2i) -> PackedStringArray:
	var kinds: Array[String] = []
	for ground: Ground in _entries:
		if ground.cell == cell and ground.kind not in kinds:
			kinds.append(ground.kind)
	var details: PackedStringArray = []
	for kind: String in kinds:
		match kind:
			"burn":
				details.append(tr("불 장판: 진입 화상은 칸마다 턴당 1회"))
			"fog":
				details.append(tr("독안개: 진입 판정은 칸마다 턴당 1회"))
			"oil":
				details.append(tr("기름 장판: 판정은 턴당 1회"))
				details.append(tr("기름 장판: 불이 닿으면 이어진 칸까지 불이 붙음"))
			"antlion":
				details.append(tr("개미지옥: 나갈 때 힘 내성 %d 이상\n실패 시 이동력 모두 소모") % _dc_at(cell))
				details.append(tr("개미지옥: 깐 마법사에게는 영향 없음"))
			"sandstorm":
				details.append(tr("모래폭풍: 판정 없이 아군과 적 모두\n깔릴 때, 지나갈 때는 피해 없음"))
				details.append(tr("모래폭풍: 깐 마법사에게는 영향 없음"))
	if not details.is_empty() or "water" in kinds:
		details.append(tr("남은 턴: 깐 유닛의 턴이 올 때마다 1 감소"))
	return details


## 시전자의 독안개 중 남은 기간 값의 종류 수. 한 턴에 한 번만 시전하므로 같은 시전의 칸은 같은 값이라 유효한 시전 수가 된다.
func fog_cast_count(caster: CombatUnit) -> int:
	var durations: Array[int] = []
	for ground: Ground in _entries:
		if ground.kind == "fog" and ground.source == caster and ground.turns_left not in durations:
			durations.append(ground.turns_left)
	return durations.size()


## caster가 시전한 독안개가 덮은 칸. caster가 null이면 모든 독안개 칸이다.
func fog_cells(caster: CombatUnit = null) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for ground: Ground in _entries:
		if ground.kind == "fog" and (caster == null or ground.source == caster) and ground.cell not in cells:
			cells.append(ground.cell)
	return cells


## caster가 유지하는 모래 장판의 칸.
func sand_cells(caster: CombatUnit, kind: String) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for ground: Ground in _entries:
		if ground.kind == kind and ground.source == caster:
			cells.append(ground.cell)
	return cells


func has_sand() -> bool:
	return _entries.any(func(ground: Ground) -> bool: return ground.kind in SAND_KINDS)


## 개미지옥이 unit의 이동을 붙잡는지(이동력 반감·탈출 판정). 깐 마법사는 자기 것에 붙잡히지 않는다.
func antlion_holds(unit: CombatUnit) -> bool:
	return _entries.any(func(ground: Ground) -> bool:
		return ground.kind == "antlion" and ground.cell == unit.cell and ground.source != unit)


## unit이 지금 칸의 개미지옥에서 나갈 때의 DC. 붙잡히지 않으면 0이다. 겹친 칸은 가장 높은 것을 쓴다.
func antlion_dc_at(unit: CombatUnit) -> int:
	return _dc_at(unit.cell, unit)


func _dc_at(cell: Vector2i, immune: CombatUnit = null) -> int:
	var dc: int = 0
	for ground: Ground in _entries:
		if ground.kind == "antlion" and ground.cell == cell and ground.source != immune:
			dc = maxi(dc, ground.dc)
	return dc


func _source_at(cell: Vector2i, kind: String) -> CombatUnit:
	for ground: Ground in _entries:
		if ground.kind == kind and ground.cell == cell:
			return ground.source
	return null


## 가운데 칸 center의 3×3에서 모래 장판이 깔리는 칸: 맵 안의 바닥, 벽·박스·바위 아님, 가운데 바닥과 높이 차 1 이하(독안개 규칙).
## 가운데가 박스·바위 칸이어도 고를 수 있고 그 칸만 빠진다(기름과 같음). 가운데가 고를 수 없는 칸이면 비어 있다.
func sand_sites(center: Vector2i) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	var grid: CombatGrid = _resolution.grid
	if not grid.is_aimable(center):
		return cells
	for y: int in range(-1, 2):
		for x: int in range(-1, 2):
			var cell: Vector2i = center + Vector2i(x, y)
			if oil_site_ok(center, cell):
				cells.append(cell)
	return cells


## 시전자의 모래 장판을 깐다. 같은 종류는 시전자마다 하나라서 이전 것은 먼저 지운다. 칸 위 유닛에게 즉시 판정이나 피해는 없다.
func place_sand(caster: CombatUnit, center: Vector2i, kind: String) -> void:
	var kept: Array[Ground] = _entries.filter(func(ground: Ground) -> bool: return ground.kind != kind or ground.source != caster)
	_entries = kept
	var dc: int = CombatActionRules.antlion_dc(caster.get_ability_sides(CombatUnit.Ability.WILL)) if kind == "antlion" else 0
	var sites: Array[Vector2i] = sand_sites(center)
	for cell: Vector2i in sites:
		_entries.append(Ground.new(caster, cell, kind, dc))
	_sync_antlion()
	_resolution.logged.emit(tr("%s %s: %d칸") % [caster.get_display_name(), CombatActionRules.NAMES[kind], sites.size()])
	_resolution.changed.emit()


## 집중이 끝나면 시전자의 그 모래 장판이 바로 사라진다(시전자 사후에도 남는 장판 기본값의 예외).
func remove_sand(caster: CombatUnit, kind: String) -> void:
	_entries.assign(_entries.filter(func(ground: Ground) -> bool: return ground.kind != kind or ground.source != caster))
	_sync_antlion()


## 개미지옥 칸을 떠나기 직전의 힘 내성. 실패하면 이동이 취소되고 그 턴의 이동력을 모두 잃는다.
## 칸을 떠나지 않으므로 기회 공격도 없다. 개미지옥 칸이 아니면 굴리지 않고 참이다.
func try_leave_antlion(unit: CombatUnit) -> bool:
	if not antlion_holds(unit):
		return true
	var ability: CombatUnit.Ability = CombatUnit.Ability.STRENGTH
	var dc: int = antlion_dc_at(unit)
	var saved: CombatChecks.RollResult = _resolution.perform_background_save(unit, ability, dc)
	_resolution.log_save(unit, tr("개미지옥 탈출 힘 내성굴림"), ability, saved, dc, CombatActionRules.save_factors(unit, ability))
	if saved.success:
		return true
	unit.movement_left = 0
	_resolution.icon_feedback.emit(unit, "halt", "")
	_resolution.changed.emit()
	return false


## 물 칸의 규칙(CombatGrid.is_water)이 읽는, 물병으로 만든 칸을 맞춘다.
func _sync_water() -> void:
	if _resolution == null or _resolution.grid == null:
		return
	_resolution.grid.poured_cells.clear()
	for ground: Ground in _entries:
		if ground.kind == "water":
			_resolution.grid.poured_cells.append(ground.cell)


## 명중굴림 불리(CombatGrid.attack_preview)가 읽는 개미지옥 칸을 맞춘다.
func _sync_antlion() -> void:
	if _resolution == null or _resolution.grid == null:
		return
	var grid: CombatGrid = _resolution.grid
	grid.antlion_cells.clear()
	grid.antlion_owners.clear()
	for ground: Ground in _entries:
		if ground.kind == "antlion":
			grid.antlion_owners[ground.cell] = null if ground.cell in grid.antlion_cells else ground.source
			grid.antlion_cells.append(ground.cell)
