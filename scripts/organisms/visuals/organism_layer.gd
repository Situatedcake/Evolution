class_name OrganismLayer
extends Node2D

const DIVISION_DURATION := 3.2

class Division:
	var parent_id: int
	var child_id: int
	var started_at: float

var simulation: SimulationManager
var selected_id := 0
var visuals: Dictionary[int, OrganismVisual] = {}
var divisions: Dictionary[int, Division] = {}
var _organism_cells: Array[Organism] = []
var _render_timer := 0.0
var _camera_transform := Transform2D()


func setup(source: SimulationManager) -> void:
	simulation = source
	simulation.organism_removed.connect(remove_visual)
	simulation.cell_divided.connect(begin_division)
	simulation.organism_added.connect(refresh_cells)


func refresh_cells(_id: int) -> void:
	_organism_cells.assign(simulation.organisms.values())
	queue_redraw()


func begin_division(parent_id: int, child_id: int) -> void:
	if divisions.has(parent_id):
		end_division(divisions[parent_id])
	var pair := Division.new()
	pair.parent_id = parent_id
	pair.child_id = child_id
	pair.started_at = simulation.simulation_time
	divisions[parent_id] = pair
	divisions[child_id] = pair


func end_division(pair: Division) -> void:
	divisions.erase(pair.parent_id)
	divisions.erase(pair.child_id)


func remove_visual(id: int) -> void:
	visuals.erase(id)
	if divisions.has(id):
		end_division(divisions[id])
	if selected_id == id:
		selected_id = 0


func refresh() -> void:
	_render_timer -= get_process_delta_time()
	var current_transform := get_canvas_transform()
	if _render_timer > 0.0 and divisions.is_empty() and _camera_transform == current_transform:
		return
	_render_timer = 0.1
	_camera_transform = current_transform
	for id: int in divisions.keys():
		var pair: Division = divisions.get(id)
		if pair != null and simulation.simulation_time - pair.started_at >= DIVISION_DURATION:
			end_division(pair)
	_organism_cells.assign(simulation.organisms.values())
	queue_redraw()


func appearance(cell: Organism) -> OrganismVisual:
	var id := cell.state.organism_id
	if not visuals.has(id):
		visuals[id] = OrganismVisual.new(cell)
	return visuals[id]


func _draw() -> void:
	if simulation == null:
		return
	var view := get_canvas_transform().affine_inverse()
	var bounds := Rect2(view * Vector2.ZERO, Vector2.ZERO).expand(view * get_viewport_rect().size).grow(90.0)
	for cell: Organism in _organism_cells:
		var id := cell.state.organism_id
		var pair: Division = divisions.get(id)
		if pair == null:
			if bounds.has_point(cell.position):
				appearance(cell).draw_at(self, cell, id == selected_id, cell.position)
		elif id == pair.parent_id:
			var child := simulation.organisms[pair.child_id]
			if bounds.has_point(cell.position) or bounds.has_point(child.position):
				var progress := clampf((simulation.simulation_time - pair.started_at) / DIVISION_DURATION, 0.0, 1.0)
				appearance(cell).draw_division(self, cell, child, appearance(child), progress, selected_id)
