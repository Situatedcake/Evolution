class_name FoodSystem
extends RefCounted

var grid: WorldGrid
var objects_by_id: Dictionary[int, FoodObject] = {}
var objects_by_section: Dictionary[int, Array] = {}
var consumed_mass: Dictionary[StringName, float] = {}
var _next_object_id := 1


func _init(source: WorldGrid) -> void:
	grid = source
	for object in grid.initial_food_objects:
		register_object(object)
	_next_object_id = maxi(_next_object_id, objects_by_id.size() + 1)


func consume(index: int, requested: float, id: StringName = FoodCatalog.BACTERIOPLANKTON) -> float:
	var field := grid.get_food_field(id)
	if field == null or index < 0 or index >= WorldGrid.COUNT or not is_finite(requested) or requested <= 0.0:
		return 0.0
	var taken := minf(requested, maxf(field.amounts[index], 0.0))
	if taken > 0.0:
		consumed_mass[id] = consumed_mass.get(id, 0.0) + taken
		grid.grazed[index] = true
		field.amounts[index] = maxf(0.0, field.amounts[index] - taken)
		grid.signal_dirty[index] = true
		grid.food_disturbed[index] = true
	return taken


func consume_at(point: Vector2, requested: float, id: StringName) -> float:
	return consume(grid.index_at(point), requested, id)


func deposit(waste_amount: float, detritus_amount: float, index: int) -> void:
	if index < 0 or index >= WorldGrid.COUNT:
		return
	var safe_waste := waste_amount if is_finite(waste_amount) else 0.0
	var safe_detritus := detritus_amount if is_finite(detritus_amount) else 0.0
	grid.waste[index] = maxf(0.0, grid.waste[index] + maxf(safe_waste, 0.0))
	if safe_detritus > 0.0:
		var field := grid.get_food_field(FoodCatalog.DETRITUS)
		var previous := field.amounts[index]
		field.amounts[index] = previous + safe_detritus
		field.capacities[index] = maxf(field.capacities[index], field.amounts[index])
		grid.signal_dirty[index] = true
		grid.food_disturbed[index] = true
	if safe_waste > 0.0 or safe_detritus > 0.0:
		grid.disturbed[index] = true


func register_object(object: FoodObject) -> void:
	if object == null or not object.available or objects_by_id.has(object.id) or not FoodCatalog.is_valid_id(object.food_type):
		return
	var definition := FoodCatalog.get_definition(object.food_type)
	if definition.storage_mode != FoodDefinition.StorageMode.OBJECT:
		return
	objects_by_id[object.id] = object
	_next_object_id = maxi(_next_object_id, object.id + 1)
	var key := section_key(object.section)
	if not objects_by_section.has(key):
		objects_by_section[key] = []
	if not objects_by_section[key].has(object.id):
		objects_by_section[key].append(object.id)
	grid.signal_dirty[key] = true
	grid.food_disturbed[key] = true


func create_object(id: StringName, point: Vector2, mass: float, radius: float, variant: int = 0) -> FoodObject:
	if not FoodCatalog.is_valid_id(id) or mass <= 0.0 or not is_finite(mass):
		return null
	var definition := FoodCatalog.get_definition(id)
	if definition.storage_mode != FoodDefinition.StorageMode.OBJECT:
		return null
	var bounded := grid.bound_position(point)
	var section := grid.cell_at(bounded)
	var created := FoodObject.new(_next_object_id, id, bounded, section, mass,
		definition.energy_density, radius, variant)
	_next_object_id += 1
	register_object(created)
	return created


func get_object(id: int) -> FoodObject:
	return objects_by_id.get(id) as FoodObject


func section_key(section: Vector2i) -> int:
	return section.y * WorldGrid.SIDE + section.x


func objects_near(point: Vector2, radius: float, type_id: StringName = FoodCatalog.RICH_ORGANIC_MATTER) -> Array[FoodObject]:
	var result: Array[FoodObject] = []
	if radius < 0.0 or not is_finite(radius):
		return result
	var first := grid.cell_at(point - Vector2.ONE * radius)
	var last := grid.cell_at(point + Vector2.ONE * radius)
	var radius_squared := radius * radius
	for y in range(first.y, last.y + 1):
		for x in range(first.x, last.x + 1):
			for object_id in objects_by_section.get(section_key(Vector2i(x, y)), []):
				var object := get_object(object_id)
				if object == null or not object.available or object.food_type != type_id:
					continue
				if point.distance_squared_to(object.position) <= radius_squared + object.radius * object.radius:
					result.append(object)
	return result


func find_object(point: Vector2, radius: float, type_id: StringName = FoodCatalog.RICH_ORGANIC_MATTER) -> FoodObject:
	if radius < 0.0 or not is_finite(radius):
		return null
	var first := grid.cell_at(point - Vector2.ONE * radius)
	var last := grid.cell_at(point + Vector2.ONE * radius)
	var radius_squared := radius * radius
	var nearest_object: FoodObject = null
	var best_distance := INF
	for y in range(first.y, last.y + 1):
		for x in range(first.x, last.x + 1):
			for object_id in objects_by_section.get(section_key(Vector2i(x, y)), []):
				var object := get_object(object_id)
				if object == null or not object.available or object.food_type != type_id:
					continue
				var distance := point.distance_squared_to(object.position)
				if distance <= radius_squared + object.radius * object.radius and distance < best_distance:
					best_distance = distance
					nearest_object = object
	return nearest_object


func objects_in_cell_range(first: Vector2i, last: Vector2i,
		 type_id: StringName = FoodCatalog.RICH_ORGANIC_MATTER) -> Array[FoodObject]:
	var result: Array[FoodObject] = []
	fill_objects_in_cell_range(result, first, last, type_id)
	return result


func fill_objects_in_cell_range(result: Array[FoodObject], first: Vector2i, last: Vector2i,
		type_id: StringName = FoodCatalog.RICH_ORGANIC_MATTER) -> void:
	result.clear()
	var min_cell := first.clampi(0, WorldGrid.SIDE - 1)
	var max_cell := last.clampi(0, WorldGrid.SIDE - 1)
	for y in range(min_cell.y, max_cell.y + 1):
		for x in range(min_cell.x, max_cell.x + 1):
			for object_id in objects_by_section.get(section_key(Vector2i(x, y)), []):
				var object := get_object(object_id)
				if object != null and object.available and object.food_type == type_id:
					result.append(object)


func consume_object(object_id: int, requested_mass: float) -> float:
	var object := get_object(object_id)
	if object == null or not object.available or not is_finite(requested_mass) or requested_mass <= 0.0:
		return 0.0
	var consumed := minf(requested_mass, object.current_mass)
	consumed_mass[object.food_type] = consumed_mass.get(object.food_type, 0.0) + consumed
	object.current_mass = maxf(0.0, object.current_mass - consumed)
	object.available = object.current_mass > 0.0001
	var key := section_key(object.section)
	grid.signal_dirty[key] = true
	grid.food_disturbed[key] = true
	if not object.available:
		object.current_mass = 0.0
		if objects_by_section.has(key):
			objects_by_section[key].erase(object_id)
			if objects_by_section[key].is_empty():
				objects_by_section.erase(key)
	return consumed


func total_object_food_energy() -> float:
	var total := 0.0
	for object in objects_by_id.values():
		if object.available:
			total += object.current_mass * object.energy_density
	return total


func total_potential_energy() -> float:
	return grid.total_grid_food_energy() + total_object_food_energy()


func sample(point: Vector2) -> Dictionary:
	var result := grid.sample(point)
	var section := grid.cell_at(point)
	var key := section_key(section)
	var amount := 0.0
	var capacity := 0.0
	var object_count := 0
	for object_id in objects_by_section.get(key, []):
		var object := get_object(object_id)
		if object == null or object.food_type != FoodCatalog.RICH_ORGANIC_MATTER:
			continue
		capacity += object.initial_mass
		if object.available:
			amount += object.current_mass
			object_count += 1
	var amounts: Dictionary = result.food_amounts
	var capacities: Dictionary = result.food_capacities
	amounts[FoodCatalog.RICH_ORGANIC_MATTER] = amount
	capacities[FoodCatalog.RICH_ORGANIC_MATTER] = capacity
	result["food_amounts"] = amounts
	result["food_capacities"] = capacities
	result["rich_object_count"] = object_count
	return result
