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
var _visible_cells: Array[Organism] = []
var _visible_viewport_size := Vector2.ZERO
var _organism_list_dirty := true
var _visible_cache_dirty := true


func setup(source: SimulationManager) -> void:
	simulation = source
	simulation.organism_removed.connect(remove_visual)
	simulation.cell_divided.connect(begin_division)
	simulation.organism_added.connect(refresh_cells)


func refresh_cells(id: int) -> void:
	if not _organism_list_dirty:
		var cell: Organism = simulation.organisms.get(id)
		if cell != null:
			_organism_cells.append(cell)
	_visible_cache_dirty = true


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
	_organism_list_dirty = true
	_visible_cache_dirty = true


func refresh() -> void:
	if not simulation.paused:
		queue_redraw()
	_render_timer -= get_process_delta_time()
	var current_transform := get_canvas_transform()
	var viewport_size := get_viewport_rect().size
	var view_changed := (
		_camera_transform != current_transform
		or _visible_viewport_size != viewport_size
	)
	if _render_timer > 0.0 and divisions.is_empty() and not view_changed and not _visible_cache_dirty:
		return
	_render_timer = 1.0 / 30.0 if not divisions.is_empty() else 0.1
	_camera_transform = current_transform
	for id: int in divisions.keys():
		var pair: Division = divisions.get(id)
		if pair != null and simulation.simulation_time - pair.started_at >= DIVISION_DURATION:
			end_division(pair)
	if not divisions.is_empty() and not view_changed and not _visible_cache_dirty:
		queue_redraw()
		return
	if _organism_list_dirty:
		_organism_cells.assign(simulation.organisms.values())
		_organism_list_dirty = false
	rebuild_visible_cells(current_transform)


func rebuild_visible_cells(current_transform: Transform2D) -> void:
	var viewport_size := get_viewport_rect().size
	if viewport_size.x <= 0.0 or viewport_size.y <= 0.0:
		return
	var view := current_transform.affine_inverse()
	var bounds := Rect2(view * Vector2.ZERO, Vector2.ZERO).expand(view * viewport_size).grow(90.0)
	for cell: Organism in _visible_cells:
		var id := cell.state.organism_id
		if not bounds.has_point(cell.position) and id != selected_id and not divisions.has(id):
			visuals.erase(id)
	_visible_cells.clear()
	for cell: Organism in _organism_cells:
		if bounds.has_point(cell.position):
			_visible_cells.append(cell)
	_visible_viewport_size = viewport_size
	_visible_cache_dirty = false
	queue_redraw()


func appearance(cell: Organism) -> OrganismVisual:
	var id := cell.state.organism_id
	if not visuals.has(id):
		visuals[id] = OrganismVisual.new(cell)
	return visuals[id]


func detail_for(cell: Organism, zoom: float) -> int:
	var projected_diameter := cell.stats.body_radius * 2.0 * zoom
	if projected_diameter >= 42.0:
		return 2
	if projected_diameter >= 14.0:
		return 1
	return 0


func _draw() -> void:
	if simulation == null:
		return
	var camera := get_viewport().get_camera_2d()
	var zoom := camera.zoom.x if camera != null else 1.0
	for cell: Organism in _visible_cells:
		var id := cell.state.organism_id
		var lod := detail_for(cell, zoom)
		var pair: Division = divisions.get(id)
		if pair == null:
			appearance(cell).draw_at(self, cell, id == selected_id, cell.previous_position.lerp(cell.position, clampf(simulation._accumulator * simulation.steps_per_second, 0.0, 1.0)), 1.0, 1.0, lod)
		elif id == pair.parent_id:
			var child := simulation.organisms[pair.child_id]
			var progress := clampf((simulation.simulation_time - pair.started_at) / DIVISION_DURATION, 0.0, 1.0)
			appearance(cell).draw_division(self, cell, child, appearance(child), progress, selected_id, lod)
