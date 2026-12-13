extends Line2D
class_name OrganismTrajectory

var organism_id := 0
var _last_points: PackedVector2Array = PackedVector2Array()


func _ready() -> void:
	width = 1.65
	gradient = Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.65, 1.0])
	gradient.colors = PackedColorArray([Color("#62dfe500"), Color("#62dfe568"), Color("#62dfe5ba")])
	antialiased = true
	z_index = 20
	texture_mode = Line2D.LINE_TEXTURE_NONE
	clear_path()


func show_organism(cell: Organism) -> void:
	if cell == null:
		clear_path()
		return
	organism_id = cell.state.organism_id
	if cell.movement_history.size() < 2:
		clear_points()
		_last_points.clear()
		return
	var candidate := PackedVector2Array()
	for point in cell.movement_history:
		candidate.append(point)
	if candidate == _last_points:
		return
	_last_points = candidate
	points = candidate
	visible = true


func clear_path() -> void:
	organism_id = 0
	_last_points.clear()
	clear_points()
	visible = false
