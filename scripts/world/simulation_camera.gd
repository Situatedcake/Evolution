class_name SimulationCamera
extends Camera2D

@export var minimum_zoom := 0.65
@export var maximum_zoom := 4.0
var target_zoom := 1.7
var extent := Vector2.ZERO
var follow_target: Node2D
var input_blocked := false


func setup(world_size: Vector2) -> void:
	extent = world_size
	position = extent * 0.5
	zoom = Vector2.ONE * target_zoom
	reset_smoothing()


func _unhandled_input(event: InputEvent) -> void:
	if input_blocked or get_viewport().gui_get_hovered_control() != null:
		return
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			target_zoom = clampf(target_zoom * 1.2, minimum_zoom, maximum_zoom)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			target_zoom = clampf(target_zoom / 1.2, minimum_zoom, maximum_zoom)
	if event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_MIDDLE:
		follow_target = null
		position -= event.relative / zoom
		constrain()


func _process(delta: float) -> void:
	if extent == Vector2.ZERO or input_blocked:
		return
	var axis := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	axis += Vector2(float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)),
		float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W)))
	if not axis.is_zero_approx():
		follow_target = null
		position += axis.normalized() * 650.0 * delta / zoom.x
	elif is_instance_valid(follow_target):
		position = follow_target.global_position
	zoom = Vector2.ONE * lerpf(zoom.x, target_zoom, 1.0 - exp(-10.0 * delta))
	constrain()


func constrain() -> void:
	var margin := (get_viewport_rect().size / zoom * 0.5).min(extent * 0.5)
	position = position.clamp(margin, extent - margin)
