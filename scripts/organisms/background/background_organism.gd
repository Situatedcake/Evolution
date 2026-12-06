extends Node2D

# Возможные состояния организма
enum State {
	WANDER,
	AVOID,
	ESCAPE,
	REST
}

# Настройки движения
@export_group("Movement")
@export var base_speed: float = 35.0
@export var acceleration: float = 2.5
@export var rotation_speed: float = 2.0
@export var rotate_body: bool = false
@export var direction_change_interval: float = 4.0
@export var screen_margin: float = 100.0

# Настройки взаимодействия
@export_group("Interaction")
@export var avoid_radius: float = 150.0
@export var avoid_speed: float = 80.0
@export var escape_speed: float = 180.0
@export var escape_duration: float = 1.5
@export_range(10.0, 60.0, 1.0)
var avoid_angle: float = 25.0

@export var avoid_turn_speed: float = 1.5

@export_group("Activity")
@export var rest_enabled: bool = true

@export var min_activity_duration: float = 5.0
@export var max_activity_duration: float = 12.0

@export var min_rest_duration: float = 1.5
@export var max_rest_duration: float = 4.0

# Ссылки на дочерние узлы
@onready var visual: Node2D = $Visual
@onready var interaction_area: Area2D = $InteractionArea

# Текущее состояние организма
var current_state: State = State.WANDER

# Параметры движения
var velocity: Vector2 = Vector2.ZERO
var direction: Vector2 = Vector2.RIGHT
var wander_direction: Vector2 = Vector2.RIGHT
var escape_direction: Vector2 = Vector2.RIGHT
var avoidance_side: float = 1.0

# Внутренние таймеры
var direction_timer: float = 0.0
var escape_timer: float = 0.0
var activity_timer: float = 0.0
var rest_timer: float = 0.0
var _visual_update_timer := 0.0
var _visual_elapsed := 0.0
var _visual_is_active := true

func _ready() -> void:
	start_activity()

	direction = wander_direction
	velocity = direction * base_speed

	interaction_area.input_event.connect(
		_on_interaction_input_event
	)

func _process(delta: float) -> void:
	# Организмы меню остаются активными за пределами кадра, но не обновляют
	# дорогую форму и органеллы, пока игрок их не видит.
	_visual_update_timer -= delta
	_visual_elapsed = minf(_visual_elapsed + delta, 1.0 / 30.0)
	var camera := get_viewport().get_camera_2d()
	var inside_view := true
	if camera != null and camera.enabled:
		var bounds := camera.get_viewport_rect()
		var point := camera.get_canvas_transform() * global_position
		inside_view = bounds.grow(screen_margin).has_point(point)
	if not inside_view:
		set_visual_processing(false)
		update_state(delta)
		update_movement(delta)
		if rotate_body:
			update_rotation(delta)
		handle_screen_bounds()
		return
	set_visual_processing(true)

	update_state(delta)
	if _visual_update_timer > 0.0:
		update_movement(delta)
		if rotate_body:
			update_rotation(delta)
		handle_screen_bounds()
		return
	_visual_update_timer = 1.0 / 30.0
	update_visual_activity(_visual_elapsed)
	_visual_elapsed = 0.0
	update_movement(delta)

	if rotate_body:
		update_rotation(delta)
	elif visual.has_method("set_movement_direction"):
		visual.set_movement_direction(
			visual.to_local(
				visual.global_position + velocity
			),
			delta
		)

	handle_screen_bounds()


func set_visual_processing(active: bool) -> void:
	if _visual_is_active == active:
		return
	_visual_is_active = active
	visual.propagate_call("set_process", [active])


func update_state(delta: float) -> void:
	# Побег имеет наивысший приоритет
	if escape_timer > 0.0:
		escape_timer -= delta
		current_state = State.ESCAPE
		return

	# Реакция на приближение курсора
	var mouse_distance := global_position.distance_to(
		get_global_mouse_position()
	)

	if mouse_distance < avoid_radius:
		if current_state != State.AVOID:
			start_activity()
			choose_avoidance_side()

		current_state = State.AVOID
		return

	# Возвращение к обычной активности
	if current_state == State.AVOID \
	or current_state == State.ESCAPE:
		start_activity()

	# Если покой отключён
	if not rest_enabled:
		rest_timer = 0.0
		current_state = State.WANDER
		return

	# Обработка покоя
	if rest_timer > 0.0:
		rest_timer -= delta
		if rest_timer <= 0.0:
			start_activity()
			current_state = State.WANDER
		else:
			current_state = State.REST
		return

	# Обработка активного периода
	activity_timer -= delta

	if activity_timer <= 0.0:
		start_rest()
		return
	current_state = State.WANDER


func update_movement(delta: float) -> void:
	var target_speed := base_speed
	if current_state == State.WANDER:
		if visual.has_method("get_speed_multiplier"):
			target_speed *= float(
				visual.call("get_speed_multiplier")
			)
			
	match current_state:
		State.WANDER:
			direction_timer -= delta

			if direction_timer <= 0.0:
				choose_random_direction()

			direction = wander_direction

		State.AVOID:
			update_avoidance_direction(delta)

			target_speed = lerpf(
				base_speed,
				avoid_speed,
				0.35
			)

		State.ESCAPE:
			direction = escape_direction
			target_speed = escape_speed

		State.REST:
			target_speed = 0.0

	var target_velocity := direction * target_speed

	var weight := 1.0 - exp(-acceleration * delta)

	velocity = velocity.lerp(
		target_velocity,
		weight
	)

	global_position += velocity * delta

func update_rotation(delta: float) -> void:
	interaction_area.rotation = visual.rotation
	if velocity.length_squared() < 0.01:
		return

	var target_angle := velocity.angle()
	var weight := 1.0 - exp(-rotation_speed * delta)

	visual.rotation = lerp_angle(
		visual.rotation,
		target_angle,
		weight
	)

func update_visual_activity(delta: float) -> void:
	if visual.has_method("set_activity"):
		var activity: float = 1.0

		match current_state:
			State.REST:
				activity = 0.0

			State.WANDER:
				activity = 1.0

			State.AVOID:
				activity = 1.4

			State.ESCAPE:
				activity = 2.0

		visual.call(
			"set_activity",
			activity,
			delta
		)

func choose_random_direction() -> void:
	var random_angle := randf_range(0.0, TAU)

	wander_direction = Vector2.RIGHT.rotated(
		random_angle
	)

	direction_timer = randf_range(
		direction_change_interval * 0.5,
		direction_change_interval * 1.5
	)

func handle_screen_bounds() -> void:
	var bounds := get_viewport_rect()
	var pos := global_position

	if pos.x < bounds.position.x - screen_margin:
		pos.x = bounds.end.x + screen_margin

	elif pos.x > bounds.end.x + screen_margin:
		pos.x = bounds.position.x - screen_margin

	if pos.y < bounds.position.y - screen_margin:
		pos.y = bounds.end.y + screen_margin

	elif pos.y > bounds.end.y + screen_margin:
		pos.y = bounds.position.y - screen_margin
		
	global_position = pos

func _on_interaction_input_event(
	_viewport: Node,
	event: InputEvent,
	_shape_idx: int
) -> void:

	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			escape_direction = (
				global_position - get_global_mouse_position()
			).normalized()
			if escape_direction.is_zero_approx():
				escape_direction = Vector2.RIGHT.rotated(
					randf_range(0.0, TAU)
				)
			escape_timer = escape_duration
			current_state = State.ESCAPE
			
func start_activity() -> void:
	rest_timer = 0.0
	activity_timer = randf_range(
		min_activity_duration,
		max_activity_duration
	)
	choose_random_direction()


func start_rest() -> void:
	rest_timer = randf_range(
		min_rest_duration,
		max_rest_duration
	)
	current_state = State.REST

func choose_avoidance_side() -> void:
	var forward := velocity.normalized()

	if forward.is_zero_approx():
		forward = direction.normalized()

	var to_mouse := (
		get_global_mouse_position() - global_position
	).normalized()

	var cross := forward.cross(to_mouse)

	if absf(cross) < 0.05:
		avoidance_side = -1.0 if randf() < 0.5 else 1.0
	else:
		avoidance_side = -signf(cross)
		
		
func update_avoidance_direction(delta: float) -> void:
	var to_mouse := (
		get_global_mouse_position() - global_position
	).normalized()

	if to_mouse.is_zero_approx():
		return

	if direction.is_zero_approx():
		direction = Vector2.RIGHT

	var forward := direction.normalized()

	# Проверяем, находится ли курсор
	# впереди организма
	var alignment := forward.dot(to_mouse)

	if alignment <= 0.0:
		return

	# Вычисляем безопасное направление
	var target_direction := to_mouse.rotated(
		deg_to_rad(90.0 + avoid_angle)
		* avoidance_side
	)

	var turn_difference := wrapf(
		target_direction.angle() - forward.angle(),
		-PI,
		PI
	)

	# Ограничиваем скорость поворота
	var max_turn := avoid_turn_speed * delta

	var turn := clampf(
		turn_difference,
		-max_turn,
		max_turn
	)

	direction = forward.rotated(turn).normalized()
