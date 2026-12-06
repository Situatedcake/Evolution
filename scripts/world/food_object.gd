class_name FoodObject
extends RefCounted

var id: int
var food_type: StringName
var position: Vector2
var section: Vector2i
var initial_mass: float
var current_mass: float
var energy_density: float
var radius: float
var visual_variant: int
var available := true


func _init(object_id: int, type_id: StringName, point: Vector2, cell: Vector2i,
		mass: float, density: float, object_radius: float, variant: int) -> void:
	id = object_id
	food_type = type_id
	position = point
	section = cell
	initial_mass = maxf(mass, 0.0)
	current_mass = initial_mass
	energy_density = maxf(density, 0.0)
	radius = maxf(object_radius, 0.1)
	visual_variant = variant
	available = current_mass > 0.0
