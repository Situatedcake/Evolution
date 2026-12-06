class_name FoodSystem
extends RefCounted

var grid: WorldGrid


func _init(source: WorldGrid) -> void:
	grid = source


func consume(i: int, requested: float) -> float:
	if not is_finite(requested) or requested <= 0.0:
		return 0.0
	var taken := minf(requested, grid.food[i])
	if taken > 0.0:
		grid.food[i] -= taken
		grid.food_disturbed[i] = true
	return taken


func deposit(i: int, waste: float, detritus: float) -> void:
	grid.waste[i] += maxf(waste, 0.0)
	grid.detritus[i] += maxf(detritus, 0.0)
	grid.disturbed[i] = true
