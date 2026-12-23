class_name CombatGrounds
extends RefCounted
## 전투 장판(불·독안개·기름·개미지옥)과 갈라진 대지의 임시 낭떠러지, 속성 반응·나무 불탐·저장/검증을 함께 관리한다.

## 기름 장판의 지속(시전자 턴)과 미끌거림 DC(장판 정의의 고정값).
const TURNS: int = 3
const SLIP_DC: int = 4
## 개미지옥 칸을 떠날 때의 힘 내성 DC(마법사 문서, 고정값).
const ESCAPE_DC: int = 10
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
	var entered: Array[CombatUnit] = []

	## fog는 시전 때 기록한 save_dc를 쓴다. 시전마다 칸 하나에 기록 하나를 둔다.
	## 개미지옥·갈라진 대지는 시전자의 집중이 지속을 정하므로 turns_left를 1로 두고 줄이지 않는다.
	func _init(caster: CombatUnit, position: Vector2i, effect: String, save_dc: int = 0) -> void:
		source = caster
		cell = position
		kind = effect
		turns_left = {"burn": 2, "oil": CombatGrounds.TURNS, "antlion": 1, "fissure": 1}.get(kind, 4)
		dc = {"fog": save_dc, "oil": CombatGrounds.SLIP_DC, "antlion": CombatGrounds.ESCAPE_DC}.get(kind, 0)


var _entries: Array[Ground] = []
## 이번 전투에서 탄 나무 칸. 전투를 다시 열면 비고 저장에 들어간다.
var burned_trees: Array[Vector2i] = []
## 갈라진 대지가 grid.pits에 더한 칸. 원래 낭떠러지 칸은 들어가지 않아 복구할 때 지우지 않는다.
var _fissure_pits: Array[Vector2i] = []
var _resolution: CombatResolution
var _status_clock: CombatStatusClock


static func reaction(attribute: String, ground_kind: String) -> String:
	return REACTIONS.get(attribute, {}).get(ground_kind, "")


## 중심과 상하좌우 4칸(곡사 반경 1의 십자 5칸). 맵과 막힌 칸은 호출자가 거른다.
static func cross_cells(center: Vector2i) -> Array[Vector2i]:
	var cells: Array[Vector2i] = [center]
	for offset: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
		cells.append(center + offset)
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
	# 새 전투의 grid.pits는 스테이지에서 다시 만들었으므로 지난 칸을 지우지 않고 기록만 비운다.
	_fissure_pits.clear()
	_sync_antlion()


func all() -> Array[Ground]:
	return _entries.duplicate()


## 테스트나 통제 fixture에서 장판 항목을 직접 추가한다.
func add(source: CombatUnit, cell: Vector2i, kind: String, save_dc: int = 0) -> Ground:
	var ground: Ground = Ground.new(source, cell, kind, save_dc)
	_entries.append(ground)
	return ground


## 특정 종류의 장판을 모두 지운다.
func remove_kind(kind: String) -> void:
	_entries.assign(_entries.filter(func(ground: Ground) -> bool: return ground.kind != kind))


func save_state(units: Array[CombatUnit]) -> Dictionary:
	var saved_grounds: Array = []
	for ground: Ground in _entries:
		saved_grounds.append([units.find(ground.source), ground.cell, ground.kind, ground.turns_left,
			ground.entered.map(func(unit: CombatUnit) -> int: return units.find(unit)), ground.dc])
	return {"grounds": saved_grounds, "burned_trees": burned_trees.duplicate()}


func load_state(data: Dictionary, units: Array[CombatUnit], grid: CombatGrid) -> void:
	_entries.clear()
	for saved: Array in data.grounds:
		var ground: Ground = Ground.new(units[saved[0]], saved[1], saved[2])
		ground.turns_left = saved[3]
		ground.dc = saved[5]
		for index: int in saved[4]:
			ground.entered.append(units[index])
		_entries.append(ground)
	_sync_antlion()
	_sync_fissure()
	burned_trees.clear()
	for saved: Vector2i in data.burned_trees:
		if grid.burn_tree(saved):
			burned_trees.append(saved)


static func is_valid_state(data: Variant, count: int, map_size: Vector2i, tree_cells: Array[Vector2i] = []) -> bool:
	var area: Rect2i = Rect2i(Vector2i.ZERO, map_size)
	if not (data is Dictionary and data.get("grounds") is Array and data.grounds.size() <= area.get_area() * 2
			and data.get("burned_trees") is Array and data.burned_trees.size() <= tree_cells.size()):
		return false
	var burned: Array = data.burned_trees
	if not burned.all(func(saved: Variant) -> bool:
			return saved is Vector2i and saved in tree_cells and burned.count(saved) == 1):
		return false
	var unit_index: Callable = func(index: Variant) -> bool: return index is int and index >= 0 and index < count
	return data.grounds.all(func(saved: Variant) -> bool:
		return (saved is Array and saved.size() == 6 and unit_index.call(saved[0])
			and saved[1] is Vector2i and area.has_point(saved[1]) and saved[2] in ["burn", "fog", "oil", "antlion", "fissure"]
			and saved[3] is int and saved[3] >= 1 and saved[3] <= 4
			and saved[4] is Array and saved[4].size() <= count and saved[4].all(unit_index)
			and saved[5] is int and saved[5] >= 0 and saved[5] <= CombatUnit.SAVED_INT_LIMIT
			and (saved[5] == 0 and saved[3] <= 2 if saved[2] == "burn" else (saved[5] > 0 or saved[2] == "fissure"))
			and (saved[5] == SLIP_DC and saved[3] <= TURNS if saved[2] == "oil" else true)
			and (saved[5] == ESCAPE_DC and saved[3] == 1 and saved[4].is_empty() if saved[2] == "antlion" else true)
			and (saved[5] == 0 and saved[3] == 1 and saved[4].is_empty() if saved[2] == "fissure" else true)))


func oil_at(cell: Vector2i) -> Ground:
	for ground: Ground in _entries:
		if ground.kind == "oil" and ground.cell == cell:
			return ground
	return null


func _oil_cells() -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for ground: Ground in _entries:
		if ground.kind == "oil" and ground.cell not in cells:
			cells.append(ground.cell)
	return cells


## 기름을 깔 수 있는 칸: 맵 안의 바닥, 벽·박스·바위 아님, 중심과 높이 차 1 이하. 물 칸도 된다.
func oil_site_ok(center: Vector2i, cell: Vector2i) -> bool:
	var grid: CombatGrid = _resolution.grid
	return (grid.is_floor(cell) and not grid.is_blocked(cell)
		and absi(grid.height_at(center) - grid.height_at(cell)) <= 1)


## 목표 칸 center에 던졌을 때 실제로 기름이 깔리는 칸. 생성과 미리보기가 함께 쓴다.
## 중심이 박스·바위 칸이어도 고를 수 있고, 그 칸만 빠진 나머지가 깔린다. 중심이 고를 수 없는 칸이면 비어 있다.
func oil_sites(center: Vector2i) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	var grid: CombatGrid = _resolution.grid
	if not grid.is_aimable(center):
		return cells
	for cell: Vector2i in cross_cells(center):
		if oil_site_ok(center, cell):
			cells.append(cell)
	return cells


## 중심의 십자 5칸에 기름 장판을 깐다. 같은 칸은 하나이고 다시 깔면 기간만 3으로 갱신한다(원 시전자 유지).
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
	_resolution.logged.emit(tr("%s 기름 장판: %d, %d · %d칸") % [source.get_display_name(), center.x, center.y, placed.size()])
	# 불 장판 칸에 기름이 생겨도 닿은 것으로 본다(전투 설계 6장). 점화된 기름 칸에는 물 칸을 빼고 새 불 장판이 남는다.
	for ground: Ground in _entries.duplicate():
		if ground.kind == "burn" and ground.cell in placed and oil_at(ground.cell) != null:
			_entries.erase(ground)
			var alive: bool = is_instance_valid(ground.source) and ground.source in units and ground.source.hit_points > 0
			ignite(ground.cell, ground.source if alive else source)
	_resolution.changed.emit()
	return true


func create_ground(source: CombatUnit, cell: Vector2i, kind: String) -> bool:
	var grid: CombatGrid = _resolution.grid
	var units: Array[CombatUnit] = _resolution.units
	if (not is_instance_valid(source) or source not in units or source.hit_points <= 0
		or kind != "burn" or not grid.is_floor(cell) or grid.is_blocked(cell)
		or cell in grid.water_cells):
		# 물 칸에는 불 장판이 생기지 않는다(환경요소 6장). 기름 점화로 깔면 칸마다 이 검사를 지나 물 칸만 빠진다.
		return false
	# 불이 기름 칸에 닿으면 점화하고 불탄 기름 칸(물 칸 제외)에 불 장판을 남긴다.
	if oil_at(cell) != null:
		return ignite(cell, source)
	var refreshed: bool = false
	var owner: CombatUnit = source
	for ground: Ground in _entries:
		if ground.cell == cell and ground.kind == "burn":
			ground.turns_left = 2
			owner = ground.source
			refreshed = true
			break
	if not refreshed:
		_entries.append(Ground.new(source, cell, "burn"))
	_resolution.logged.emit(tr("%s %s 장판 %s: %d, %d") % [owner.get_display_name(),
		tr("불"), tr("갱신") if refreshed else tr("생성"), cell.x, cell.y])
	_resolution.changed.emit()
	return true


## 속성 동작이 칸에 닿았을 때 반응표(REACTIONS)를 적용한다. 화염은 기름을 점화하고, 물은 닿은 칸의 기름과 불 장판을 지운다.
func touch_attribute(cell: Vector2i, attribute: String, source: CombatUnit) -> bool:
	var grid: CombatGrid = _resolution.grid
	if attribute == "fire" and grid.burn_tree(cell):
		burned_trees.append(cell)
		_resolution.logged.emit(tr("나무가 불탐: %d, %d") % [cell.x, cell.y])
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
		_resolution.logged.emit(tr("속성: 장판 삭제 %d, %d") % [cell.x, cell.y])
		_resolution.changed.emit()
	return removed


## 화염이 기름 칸에 닿았다: 이어진 기름 칸 전체가 타고, 그 칸 위의 모든 살아 있는 유닛(점화한 유닛 포함)이 화상 2중첩을 받는다.
## 물 칸 위의 유닛은 화상을 받지 않는다(apply_status의 기존 규칙).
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
	_resolution.logged.emit(tr("%s 점화: 기름 %d칸") % [igniter.get_display_name(), burned.size()])
	if start_revision != _resolution.revision or _resolution.is_over():
		return true
	_resolution.oil_ignited.emit(burned)
	for unit: CombatUnit in units.duplicate():
		if start_revision != _resolution.revision or _resolution.is_over():
			return true
		if unit.hit_points > 0 and unit.cell in burned and _status_clock.apply_status(igniter, unit, "burn"):
			_status_clock.apply_status(igniter, unit, "burn")
			_resolution.logged.emit(tr("%s 점화: 화상 2중첩") % unit.get_display_name())
	for burned_cell: Vector2i in burned:
		if start_revision != _resolution.revision or _resolution.is_over():
			return true
		create_ground(igniter, burned_cell, "burn")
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


## 솜씨 내성굴림(DC 4). 실패하면 넘어진다. 보스와 두더지 발은 면역이다. 굴림은 성공과 무관하게 이번 턴의 기름 1회로 쓴다. 참이면 제자리를 지킨 것이다.
func _slip_roll(unit: CombatUnit) -> bool:
	if unit.is_boss() or unit.has_mole_feet():
		return true  # 굴림 없이 제자리를 지킨다.
	var ability: CombatUnit.Ability = CombatUnit.Ability.FINESSE
	var sides: int = unit.get_ability_sides(ability)
	_status_clock.mark_oil_slipped(unit)
	var saved: CombatChecks.RollResult = _resolution.perform_background_save(unit, ability, SLIP_DC)
	var slip_reason: String = _resolution.save_reason(unit, ability)
	_resolution.logged.emit(tr("%s 미끌거림(솜씨 내성%s): 솜씨 d%d %s %+d = %d / DC %d · %s") % [unit.get_display_name(),
		"" if slip_reason.is_empty() else " · " + slip_reason, sides, str(saved.rolls), saved.added(), saved.total, SLIP_DC, _resolution.save_outcome(saved)])
	if saved.success:
		return true
	_status_clock.apply_fallen(unit)
	return false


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
		if ground.kind != "burn" or not is_instance_valid(ground.source):
			continue
		if entering:
			if unit in ground.entered:
				continue
			ground.entered.append(unit)
		if _status_clock.apply_status(ground.source, unit, "burn", 0, true):
			_resolution.logged.emit(tr("%s %s 장판: %s 부여") % [unit.get_display_name(), tr("불"), tr("화상")])


## 독안개 칸의 건강 내성굴림. 칸 단위로 한 번 굴리고 그 칸의 모든 독안개 기록에 진입을 남긴다.
## 시전자가 쓰러졌어도 장판은 남으므로 시전자의 생사를 보지 않는다. DC는 칸에서 가장 먼저 시전한 기록을 쓴다.
func apply_fog(unit: CombatUnit, entering: bool) -> void:
	if not is_instance_valid(unit) or unit.hit_points <= 0 or _resolution.is_over() or unit.is_poison_immune():
		return
	var fogs: Array[Ground] = []
	for ground: Ground in _entries:
		if ground.kind == "fog" and ground.cell == unit.cell:
			fogs.append(ground)
	if fogs.is_empty() or entering and fogs.all(func(ground: Ground) -> bool: return unit in ground.entered):
		return
	for ground: Ground in fogs:
		if unit not in ground.entered:
			ground.entered.append(unit)
	var start_revision: int = _resolution.revision
	var health_sides: int = unit.get_ability_sides(CombatUnit.Ability.HEALTH)
	var saved: CombatChecks.RollResult = _resolution.perform_background_save(unit, CombatUnit.Ability.HEALTH, fogs[0].dc)
	var fog_reason: String = _resolution.save_reason(unit, CombatUnit.Ability.HEALTH)
	_resolution.logged.emit(tr("%s 독안개(건강 내성%s): 건강 d%d %s %+d = %d / DC %d · %s") % [unit.get_display_name(),
		"" if fog_reason.is_empty() else " · " + fog_reason, health_sides, str(saved.rolls), saved.added(), saved.total, fogs[0].dc, _resolution.save_outcome(saved)])
	if not _resolution.is_same_combat(unit, start_revision) or saved.success or unit.get_status_count("poison") >= 3:
		return
	# 독안개로 얻은 독 중첩은 기간이 없고(turns_left 0) 시전자가 쓰러져도 남는다. 제거 DC는 고정 4다.
	_status_clock.apply_fog_poison(fogs[0].source, unit, POISON_DC)


## 독안개를 영역에 깔고 시전 순간 영역 안의 유닛이 바로 내성굴림을 한다(진입 1회로 소비).
func place_fog(caster: CombatUnit, cell: Vector2i, area: Array[Vector2i], dc: int) -> void:
	for area_cell: Vector2i in area:
		_entries.append(Ground.new(caster, area_cell, "fog", dc))
	var start_revision: int = _resolution.revision
	_resolution.logged.emit(tr("%s 독안개 시전: %d, %d · DC %d") % [caster.get_display_name(), cell.x, cell.y, dc])
	for unit: CombatUnit in _resolution.units.duplicate():
		if start_revision != _resolution.revision or _resolution.is_over():
			break
		if unit.cell in area:
			apply_fog(unit, true)
	if start_revision == _resolution.revision:
		_resolution.changed.emit()


func clear_entered_for(unit: CombatUnit) -> void:
	for ground: Ground in _entries:
		ground.entered.erase(unit)


## 불·독안개·기름 장판은 시전자가 쓰러졌어도 시계 슬롯으로 기간을 줄인다.
func tick_persistent(caster: CombatUnit) -> void:
	for ground: Ground in _entries.duplicate():
		if ground.kind in ["burn", "fog", "oil"] and ground.source == caster:
			ground.turns_left -= 1
			if ground.turns_left == 0:
				_entries.erase(ground)
				if ground.kind == "burn":
					_resolution.logged.emit(tr("%s %s 장판 만료: %d, %d") % [caster.get_display_name(), tr("불"), ground.cell.x, ground.cell.y])
				else:
					_resolution.logged.emit(tr("%s %s 만료: %d, %d") % [caster.get_display_name(),
						tr("독안개") if ground.kind == "fog" else tr("기름 장판"), ground.cell.x, ground.cell.y])


func has_persistent_for(caster: CombatUnit) -> bool:
	return _entries.any(func(ground: Ground) -> bool: return ground.kind in ["burn", "fog", "oil"] and ground.source == caster)


## 시전자가 전투 불능이 되면 진입 기록을 지운다. 불·독안개·기름 장판은 시계 슬롯으로 유지한다.
func on_caster_incapacitated(target: CombatUnit) -> void:
	for ground: Ground in _entries:
		ground.entered.erase(target)


## 이동 경로 탐색 시 actor가 피해야 할 장판 칸 목록. 독 면역은 불·기름만 피한다.
func hazard_cells_for(actor: CombatUnit) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for ground: Ground in _entries:
		if actor.is_poison_immune() and ground.kind == "fog":
			continue
		if ground.cell not in cells:
			cells.append(ground.cell)
	return cells


## 걷기 경로(출발 칸 제외)에서 미끌거림을 굴리게 되면 그 DC 안내. 굴림은 턴마다 한 번이라 안내도 한 줄이다.
func slip_note(unit: CombatUnit, path: Array[Vector2i]) -> String:
	if not is_instance_valid(unit) or unit.is_boss() or unit.has_mole_feet() or path.is_empty() or unit.oil_slipped:
		return ""
	var leaving: bool = oil_at(unit.cell) != null
	if not leaving and not path.any(func(cell: Vector2i) -> bool: return oil_at(cell) != null):
		return ""
	return tr("미끌거림: 솜씨 내성 DC %d") % SLIP_DC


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


func antlion_at(cell: Vector2i) -> bool:
	return _entries.any(func(ground: Ground) -> bool: return ground.kind == "antlion" and ground.cell == cell)


## 개미지옥이 unit의 이동을 붙잡는지(이동력 반감·탈출 판정). 두더지 발은 붙잡히지 않는다.
func antlion_holds(unit: CombatUnit) -> bool:
	return antlion_at(unit.cell) and not unit.has_mole_feet()


## 가운데 칸 center의 3×3에서 개미지옥이 깔리는 칸: 맵 안의 바닥, 벽·박스·바위 아님, 가운데 바닥과 높이 차 1 이하(독안개 규칙).
## 가운데가 박스·바위 칸이어도 고를 수 있고 그 칸만 빠진다(기름과 같음). 가운데가 고를 수 없는 칸이면 비어 있다.
func antlion_sites(center: Vector2i) -> Array[Vector2i]:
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


## 시전자의 개미지옥을 깐다. 시전자마다 하나라서 이전 것은 먼저 지운다. 칸 위 유닛에게 즉시 판정은 없다.
func place_antlion(caster: CombatUnit, center: Vector2i) -> void:
	_entries.assign(_entries.filter(func(ground: Ground) -> bool: return ground.kind != "antlion" or ground.source != caster))
	var sites: Array[Vector2i] = antlion_sites(center)
	for cell: Vector2i in sites:
		_entries.append(Ground.new(caster, cell, "antlion"))
	_sync_antlion()
	_resolution.logged.emit(tr("%s 개미지옥: %d, %d · %d칸") % [caster.get_display_name(), center.x, center.y, sites.size()])
	_resolution.changed.emit()


## 집중이 끝나면 시전자의 개미지옥이 바로 사라진다(시전자 사후에도 남는 장판 기본값의 예외).
func remove_antlion(caster: CombatUnit) -> void:
	var kept: Array[Ground] = []
	kept.assign(_entries.filter(func(ground: Ground) -> bool: return ground.kind != "antlion" or ground.source != caster))
	if kept.size() == _entries.size():
		return
	_entries = kept
	_sync_antlion()
	_resolution.logged.emit(tr("%s 개미지옥 사라짐") % caster.get_display_name())
	_resolution.changed.emit()


## 개미지옥 칸을 떠나기 직전의 힘 내성(DC 10). 실패하면 이동이 취소되고 그 턴의 이동력을 모두 잃는다.
## 칸을 떠나지 않으므로 기회 공격도 없다. 개미지옥 칸이 아니면 굴리지 않고 참이다.
func try_leave_antlion(unit: CombatUnit) -> bool:
	if not antlion_holds(unit):
		return true
	var ability: CombatUnit.Ability = CombatUnit.Ability.STRENGTH
	var saved: CombatChecks.RollResult = _resolution.perform_background_save(unit, ability, ESCAPE_DC)
	var reason: String = _resolution.save_reason(unit, ability)
	_resolution.logged.emit(tr("%s 개미지옥 탈출(힘 내성%s): 힘 d%d %s %+d = %d / DC %d · %s") % [unit.get_display_name(),
		"" if reason.is_empty() else " · " + reason, unit.get_ability_sides(ability), str(saved.rolls), saved.added(),
		saved.total, ESCAPE_DC, _resolution.save_outcome(saved)])
	if saved.success:
		return true
	unit.movement_left = 0
	_resolution.icon_feedback.emit(unit, "halt", "")
	_resolution.changed.emit()
	return false


## 명중굴림 불리(CombatGrid.attack_preview)가 읽는 개미지옥 칸을 맞춘다.
func _sync_antlion() -> void:
	if _resolution == null or _resolution.grid == null:
		return
	_resolution.grid.antlion_cells.assign(_entries.filter(func(ground: Ground) -> bool: return ground.kind == "antlion")
		.map(func(ground: Ground) -> Vector2i: return ground.cell))


## 갈라진 대지의 가운데 칸 center와 방향 direction(상하좌우 한 칸)의 일직선 3칸.
static func fissure_line(center: Vector2i, direction: Vector2i) -> Array[Vector2i]:
	return [center - direction, center, center + direction]


## 선 칸 cell 위의 유닛이 밀려날 수 있는 칸: 선 밖 인접 4칸 중 높이 차 1 이하의 빈 바닥 칸(마법사 문서).
func fissure_push_cells(cell: Vector2i, line: Array[Vector2i]) -> Array[Vector2i]:
	var grid: CombatGrid = _resolution.grid
	return CombatGrid.bordering_cells(cell).filter(func(next: Vector2i) -> bool:
		return (next not in line and grid.is_floor(next) and not grid.is_blocked(next) and grid.unit_at(next) == null
			and grid.are_bordering(cell, next)))


## 선에서 낭떠러지가 되는 칸: 맵 안의 바닥(이미 낭떠러지가 아님), 벽·상자·바위·바위벽이 없는 칸.
## 유닛이 있는 칸은 밀어낼 칸이 있어야 한다. 없으면 그 칸만 빠져 선이 끊어진다. 생성과 미리보기가 함께 쓴다.
func fissure_sites(center: Vector2i, direction: Vector2i) -> Array[Vector2i]:
	var grid: CombatGrid = _resolution.grid
	var line: Array[Vector2i] = fissure_line(center, direction)
	return line.filter(func(cell: Vector2i) -> bool:
		return (grid.is_floor(cell) and not grid.is_blocked(cell)
			and (grid.unit_at(cell) == null or not fissure_push_cells(cell, line).is_empty())))


## 시전자의 갈라진 대지를 연다. 선 위 유닛(아군·적)은 선 밖 후보 칸 하나로 무작위로 밀려나고 낙하 피해는 없다.
## 칸을 차례로 보므로 앞 칸의 유닛이 차지한 칸은 다음 칸의 후보에서 빠진다. 낭떠러지가 된 칸을 돌려준다.
func place_fissure(caster: CombatUnit, center: Vector2i, direction: Vector2i) -> Array[Vector2i]:
	var grid: CombatGrid = _resolution.grid
	var line: Array[Vector2i] = fissure_line(center, direction)
	var opened: Array[Vector2i] = []
	var start_revision: int = _resolution.revision
	for cell: Vector2i in line:
		if not grid.is_floor(cell) or grid.is_blocked(cell):
			continue
		var unit: CombatUnit = grid.unit_at(cell)
		if unit != null:
			var choices: Array[Vector2i] = fissure_push_cells(cell, line)
			if choices.is_empty():
				_resolution.logged.emit(tr("%s 밀려날 칸이 없어 %d, %d는 그대로") % [unit.get_display_name(), cell.x, cell.y])
				if start_revision != _resolution.revision or _resolution.is_over():
					return []
				continue
			var destination: Vector2i = choices[0] if choices.size() == 1 else choices[_resolution.dice.roll(choices.size()) - 1]
			_resolution.logged.emit(tr("%s 갈라진 대지: %d, %d로 밀려남") % [unit.get_display_name(), destination.x, destination.y])
			if start_revision != _resolution.revision or _resolution.is_over():
				return []
			_resolution.land(unit, destination)
			# 착지 콜백(장판·줍기)이 전투를 다시 열거나 끝냈으면 새 전투에 칸을 더하지 않는다.
			if start_revision != _resolution.revision or _resolution.is_over():
				return []
		opened.append(cell)
	for cell: Vector2i in opened:
		_entries.append(Ground.new(caster, cell, "fissure"))
	_sync_fissure()
	_resolution.logged.emit(tr("%s 갈라진 대지: %d, %d · 낭떠러지 %d칸") % [caster.get_display_name(), center.x, center.y, opened.size()])
	_resolution.fissure_shifted.emit(opened, true)
	_resolution.changed.emit()
	return opened


## 집중이 끝나면 시전자의 갈라진 대지 칸이 원래 높이의 바닥으로 돌아온다.
func remove_fissure(caster: CombatUnit) -> void:
	var closed: Array[Vector2i] = []
	for ground: Ground in _entries.duplicate():
		if ground.kind == "fissure" and ground.source == caster:
			_entries.erase(ground)
			closed.append(ground.cell)
	if closed.is_empty():
		return
	_sync_fissure()
	_resolution.logged.emit(tr("%s 갈라진 대지 닫힘") % caster.get_display_name())
	_resolution.fissure_shifted.emit(closed, false)
	_resolution.changed.emit()


## 집중으로 유지하던 효과(개미지옥·갈라진 대지)를 지운다. 집중은 하나라 둘 중 하나만 있다.
func end_concentration(caster: CombatUnit) -> void:
	remove_antlion(caster)
	remove_fissure(caster)


## 갈라진 대지 기록을 grid.pits에 맞춘다. 높이는 건드리지 않아 칸이 돌아오면 원래 높이의 바닥이다.
func _sync_fissure() -> void:
	if _resolution == null or _resolution.grid == null:
		return
	var grid: CombatGrid = _resolution.grid
	for cell: Vector2i in _fissure_pits:
		grid.pits.erase(cell)
	_fissure_pits.clear()
	for ground: Ground in _entries:
		if ground.kind == "fissure" and not grid.pits.has(ground.cell):
			grid.pits.append(ground.cell)
			_fissure_pits.append(ground.cell)
