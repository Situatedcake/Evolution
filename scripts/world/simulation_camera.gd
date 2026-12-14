class_name SimulationCamera
extends Camera2D

@export var minimum_zoom := 0.65
@export var maximum_zoom := 4.0
var target_zoom := 1.7
var extent := Vector2.ZERO
var follow_target: Node2D
var follow_cell: Organism
var input_blocked := false


func setup(world_size: Vector2) -> void:
	extent = world_size
	position = extent * 0.5
	zoom = Vector2.ONE * target_zoom
	reset_smoothing()


func _unhandled_input(event: InputEvent) -> void:
	if input_blocked or get_tree().get_first_node_in_group("evolution_microscope") != null or get_viewport().gui_get_hovered_control() != null:
		return
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			target_zoom = clampf(target_zoom * 1.2, minimum_zoom, maximum_zoom)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			target_zoom = clampf(target_zoom / 1.2, minimum_zoom, maximum_zoom)
	if event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_MIDDLE:
		stop_following_cell()
		follow_target = null
		position -= event.relative / zoom
		constrain()


func _process(delta: float) -> void:
	if extent == Vector2.ZERO or input_blocked or get_tree().get_first_node_in_group("evolution_microscope") != null:
		return
	var axis := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	axis += Vector2(float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)),
		float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W)))
	if not axis.is_zero_approx():
		stop_following_cell()
		follow_target = null
		position += axis.normalized() * 650.0 * delta / zoom.x
	elif follow_cell != null:
		if follow_cell.state.alive:
			position = follow_cell.position
		else:
			stop_following_cell()
	elif is_instance_valid(follow_target):
		position = follow_target.global_position
	zoom = Vector2.ONE * lerpf(zoom.x, target_zoom, 1.0 - exp(-10.0 * delta))
	constrain()


func constrain() -> void:
	var margin := (get_viewport_rect().size / zoom * 0.5).min(extent * 0.5)
	position = position.clamp(margin, extent - margin)


func jump_to(point: Vector2) -> void:
	stop_following_cell()
	follow_target = null
	position = point
	constrain()
	reset_smoothing()


func follow_organism(cell: Organism) -> void:
	follow_target = null
	follow_cell = cell
	if cell != null and cell.state.alive:
		position = cell.position
		constrain()
		reset_smoothing()


func stop_following_cell() -> void:
	follow_cell = null
