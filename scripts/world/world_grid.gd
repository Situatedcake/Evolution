class_name WorldGrid
extends RefCounted

const SIDE := 256
const COUNT := SIDE * SIDE
const DEFAULT_CELL_SIZE := 48.0
var cell_size: float
var extent: Vector2
var center: Vector2
var temperature := PackedFloat32Array()
var light := PackedFloat32Array()
var natural_toxicity := PackedFloat32Array()
var fertility := PackedFloat32Array()
var grazed: Dictionary[int, bool] = {}
var waste := PackedFloat32Array()
var turbidity := PackedFloat32Array()
var food_fields: Dictionary[StringName, FoodGridField] = {}
var initial_food_objects: Array[FoodObject] = []
var disturbed: Dictionary[int, bool] = {}
var signal_dirty: Dictionary[int, bool] = {}
var food_disturbed: Dictionary[int, bool] = {}


func _init(section_size: float = DEFAULT_CELL_SIZE) -> void:
	cell_size = maxf(1.0, section_size)
	extent = Vector2.ONE * SIDE * cell_size
	center = extent * 0.5
	for field: PackedFloat32Array in [temperature, light, natural_toxicity, waste, turbidity, fertility]:
		field.resize(COUNT)
	for id in FoodCatalog.grid_ids():
		food_fields[id] = FoodGridField.new(COUNT)


func bound_position(point: Vector2) -> Vector2:
	return point.clamp(Vector2.ZERO, extent - Vector2.ONE * 0.001)


func cell_at(point: Vector2) -> Vector2i:
	return Vector2i(bound_position(point) / cell_size).clampi(0, SIDE - 1)


func index_at(point: Vector2) -> int:
	var cell := cell_at(point)
	return cell.y * SIDE + cell.x


func get_food_field(id: StringName) -> FoodGridField:
	return food_fields.get(id) as FoodGridField


func get_food_amount(id: StringName, index: int) -> float:
	var field := get_food_field(id)
	return field.amounts[index] if field != null and index >= 0 and index < COUNT else 0.0


func get_food_capacity(id: StringName, index: int) -> float:
	var field := get_food_field(id)
	return field.capacities[index] if field != null and index >= 0 and index < COUNT else 0.0


func set_food_capacity(id: StringName, index: int, value: float) -> void:
	var field := get_food_field(id)
	if field != null and index >= 0 and index < COUNT and is_finite(value):
		field.capacities[index] = maxf(value, 0.0)
		field.amounts[index] = minf(field.amounts[index], field.capacities[index])


func set_food_amount(id: StringName, index: int, value: float) -> void:
	var field := get_food_field(id)
	if field != null and index >= 0 and index < COUNT and is_finite(value):
		field.amounts[index] = clampf(value, 0.0, field.capacities[index])
		signal_dirty[index] = true
		food_disturbed[index] = true


func add_food(id: StringName, index: int, amount: float) -> float:
	var field := get_food_field(id)
	if field == null or index < 0 or index >= COUNT or not is_finite(amount) or amount <= 0.0:
		return 0.0
	var previous := field.amounts[index]
	var new_amount := previous + amount
	if not is_finite(new_amount):
		return 0.0
	var capacity := maxf(field.capacities[index], new_amount)
	field.capacities[index] = capacity
	field.amounts[index] = new_amount
	signal_dirty[index] = true
	food_disturbed[index] = true
	return field.amounts[index] - previous


func get_food_amount_at(id: StringName, point: Vector2) -> float:
	return get_food_amount(id, index_at(point))


func get_food_capacity_at(id: StringName, point: Vector2) -> float:
	return get_food_capacity(id, index_at(point))


func total_food_amount(id: StringName) -> float:
	var field := get_food_field(id)
	if field == null:
		return 0.0
	var total := 0.0
	for amount in field.amounts:
		total += amount
	return total


func total_food_capacity(id: StringName) -> float:
	var field := get_food_field(id)
	if field == null:
		return 0.0
	var total := 0.0
	for capacity_value in field.capacities:
		total += capacity_value
	return total


func total_grid_food_energy() -> float:
	var total := 0.0
	for id in FoodCatalog.grid_ids():
		total += total_food_amount(id) * FoodCatalog.get_definition(id).energy_density
	return total


func toxicity(index: int) -> float:
	return clampf(natural_toxicity[index] + waste[index] * 0.04, 0.0, 1.0)


func sample(point: Vector2) -> Dictionary:
	var i := index_at(point)
	var resource_amounts: Dictionary[StringName, float] = {}
	var resource_capacities: Dictionary[StringName, float] = {}
	for id in FoodCatalog.grid_ids():
		resource_amounts[id] = get_food_amount(id, i)
		resource_capacities[id] = get_food_capacity(id, i)
	return {"temperature": temperature[i], "light": light[i],
		"food_amounts": resource_amounts, "food_capacities": resource_capacities,
		"food": resource_amounts.get(FoodCatalog.BACTERIOPLANKTON, 0.0),
		"capacity": resource_capacities.get(FoodCatalog.BACTERIOPLANKTON, 0.0),
		"natural_toxicity": natural_toxicity[i], "toxicity": toxicity(i),
		"waste": waste[i], "detritus": get_food_amount(FoodCatalog.DETRITUS, i),
		"turbidity": turbidity[i]}
