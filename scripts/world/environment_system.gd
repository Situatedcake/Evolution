class_name EnvironmentSystem
extends RefCounted

var grid: WorldGrid


func _init(source: WorldGrid) -> void:
	grid = source


func advance(delta: float) -> Array[int]:
	var changed: Array[int] = grid.disturbed.keys()
	for i in changed:
		grid.detritus[i] *= exp(-0.06 * delta)
		grid.waste[i] *= exp(-0.09 * delta)
		if grid.detritus[i] < 0.001 and grid.waste[i] < 0.001:
			grid.detritus[i] = 0.0
			grid.waste[i] = 0.0
			grid.disturbed.erase(i)
	return changed
