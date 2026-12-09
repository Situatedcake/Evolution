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
var capacity := PackedFloat32Array()
var food := PackedFloat32Array()
var natural_toxicity := PackedFloat32Array()
var waste := PackedFloat32Array()
var detritus := PackedFloat32Array()
var turbidity := PackedFloat32Array()
var disturbed: Dictionary[int, bool] = {}
var food_disturbed: Dictionary[int, bool] = {}


func _init(section_size: float = DEFAULT_CELL_SIZE) -> void:
	cell_size = maxf(1.0, section_size)
	extent = Vector2.ONE * SIDE * cell_size
	center = extent * 0.5
	for field: PackedFloat32Array in [temperature, light, capacity, food, natural_toxicity, waste, detritus, turbidity]:
		field.resize(COUNT)


func bound_position(point: Vector2) -> Vector2:
	return point.clamp(Vector2.ZERO, extent - Vector2.ONE * 0.001)


func cell_at(point: Vector2) -> Vector2i:
	return Vector2i(bound_position(point) / cell_size).clampi(0, SIDE - 1)


func index_at(point: Vector2) -> int:
	var cell := cell_at(point)
	return cell.y * SIDE + cell.x


func toxicity(index: int) -> float:
	return clampf(natural_toxicity[index] + waste[index] * 0.04, 0.0, 1.0)


func sample(point: Vector2) -> Dictionary:
	var i := index_at(point)
	return {"temperature": temperature[i], "light": light[i], "capacity": capacity[i],
		"food": food[i], "natural_toxicity": natural_toxicity[i], "toxicity": toxicity(i),
		"waste": waste[i], "detritus": detritus[i], "turbidity": turbidity[i]}
