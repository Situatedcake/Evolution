class_name EnvironmentSystem
extends RefCounted

var grid: WorldGrid
var _detritus: FoodGridField


var signals: ChemicalSignals
var signal_time := 0.0
var food: FoodSystem
var photosynthetic_energy := 0.0
var converted_detritus := 0.0
var decayed_mass := 0.0

func _init(source: WorldGrid, resources: FoodSystem = null) -> void:
	grid = source
	food = resources
	if food != null:
		signals = ChemicalSignals.new(grid)
		_sync_dirty_sources()
	_detritus = grid.get_food_field(FoodCatalog.DETRITUS)


func advance(delta: float) -> Array[int]:
	if not is_finite(delta) or delta <= 0.0:
		return []
	for index: int in grid.grazed.keys():
		_grow(index, delta)
	var changed: Array[int] = grid.disturbed.keys()
	var conversion_fraction := 1.0 - exp(-0.02 * delta)
	var waste_remaining := exp(-0.09 * delta)
	for i in changed:
		if food != null and _detritus.amounts[i] >= 32.0 and not food.objects_by_section.has(i):
			var spent := minf(16.0, _detritus.amounts[i] * conversion_fraction)
			if spent >= 0.5:
				var point := (Vector2(i % WorldGrid.SIDE, floori(float(i) / WorldGrid.SIDE)) + Vector2.ONE * 0.5) * grid.cell_size
				if food.create_object(FoodCatalog.RICH_ORGANIC_MATTER, point, spent * 0.25, 5.0) != null:
					_detritus.amounts[i] -= spent
					converted_detritus += spent
					grid.signal_dirty[i] = true
					grid.food_disturbed[i] = true
		# No passive loss, even for sub-threshold remains. Only actual transfers
		# to consumers, bacterial growth or organic food reduce the stock.
		grid.waste[i] *= waste_remaining
		if grid.waste[i] < 0.001:
			grid.waste[i] = 0.0
			if _detritus.amounts[i] < 32.0 or food == null:
				grid.disturbed.erase(i)
	if signals != null:
		_sync_dirty_sources()
		signal_time += delta
		while signal_time >= 1.0:
			signals.advance()
			signal_time -= 1.0
	return changed

func _sync_dirty_sources() -> void:
	var tiles: Dictionary[int, int] = {}
	for i in grid.signal_dirty:
		tiles[signals._tile(i)] = i
	for index: int in tiles.values():
		signals.sync_section(index, food)
	grid.signal_dirty.clear()


func _grow(index: int, delta: float) -> void:
	var pending := false
	for id in [FoodCatalog.BACTERIOPLANKTON, FoodCatalog.MICROALGAE]:
		var field := grid.get_food_field(id)
		var cap := field.capacities[index]
		var mass := field.amounts[index]
		if cap <= 0.0 or cap - mass <= 0.001:
			continue
		pending = true
		var definition := FoodCatalog.get_definition(id)
		var suitability := maxf(0.0, 1.0 - absf(grid.temperature[index] - definition.preferred_temperature) / definition.temperature_tolerance)
		suitability *= grid.fertility[index] * (1.0 - grid.toxicity(index))
		if id == FoodCatalog.MICROALGAE:
			suitability *= grid.light[index]
		if suitability <= 0.0:
			continue
		if mass == 0.0:
			for offset in [-1, 1, -WorldGrid.SIDE, WorldGrid.SIDE]:
				var neighbor := index + int(offset)
				if neighbor < 0 or neighbor >= WorldGrid.COUNT or abs(neighbor % WorldGrid.SIDE - index % WorldGrid.SIDE) > 1:
					continue
				if field.amounts[neighbor] > 1.0:
					# Move a fraction of an adjacent living colony, never seed from nothing.
					var dispersal := 0.05 if id == FoodCatalog.MICROALGAE else 0.01
					var transfer := minf(cap, dispersal * minf(delta, 1.0))
					field.amounts[neighbor] -= transfer
					field.amounts[index] += transfer
					grid.grazed[neighbor] = true
					grid.signal_dirty[neighbor] = true
					grid.food_disturbed[neighbor] = true
					grid.signal_dirty[index] = true
					grid.food_disturbed[index] = true
					break
			continue
		var growth_rate := 0.035 if id == FoodCatalog.MICROALGAE else 0.006
		var gain := cap / (1.0 + (cap / mass - 1.0) * exp(-growth_rate * delta * suitability)) - mass
		if id == FoodCatalog.BACTERIOPLANKTON:
			gain = minf(gain, _detritus.amounts[index])
			_detritus.amounts[index] -= gain
			converted_detritus += gain
		else:
			photosynthetic_energy += gain * definition.energy_density
		if gain > 0.0:
			field.amounts[index] += gain
			grid.signal_dirty[index] = true
			grid.food_disturbed[index] = true
	if not pending:
		grid.grazed.erase(index)
