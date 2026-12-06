
extends Node2D


@export_group("Shape")
@export_range(16, 256, 1) var point_count: int = 128
@export var body_length: float = 65.0
@export var body_width: float = 24.0
@export var deformation: float = 3.0
@export var deformation_speed: float = 2.0

@export_group("Appearance")
@export var cytoplasm_color: Color = Color("#729C59")
@export var membrane_color: Color = Color("#B4D3A1")
@export var membrane_width: float = 2.0

@export_group("Flagellum")
@export var flagellum_length: float = 75.0
@export var flagellum_amplitude: float = 10.0
@export var flagellum_frequency: float = 2.0
@export var flagellum_speed: float = 12.0
@export var flagellum_width: float = 1.8
@export var flagellum_points: int = 48

@export_group("Activity")
@export var activity_transition_speed: float = 3.0
@export var resting_deformation: float = 0.15

@onready var cytoplasm: Polygon2D = $Cytoplasm
@onready var membrane: Line2D = $Membrane
@onready var flagellum: Line2D = $Flagellum

var elapsed_time: float = 0.0
var current_activity: float = 1.0
var flagellum_time: float = 0.0
var _shape_points := PackedVector2Array()
var _flagellum_points := PackedVector2Array()
var _visual_timer := 0.0
var _shape_directions := PackedVector2Array()
var _shape_angles := PackedFloat32Array()


func _ready() -> void:
	_shape_points.resize(point_count)
	_shape_directions.resize(point_count)
	_shape_angles.resize(point_count)
	for i in range(point_count):
		var angle := TAU * float(i) / float(point_count)
		_shape_angles[i] = angle
		_shape_directions[i] = Vector2(cos(angle), sin(angle))
	_flagellum_points.resize(flagellum_points + 1)
	cytoplasm.color = cytoplasm_color
	cytoplasm.antialiased = true

	membrane.default_color = membrane_color
	membrane.width = membrane_width
	membrane.closed = true
	membrane.antialiased = true
	membrane.joint_mode = Line2D.LINE_JOINT_ROUND

	flagellum.default_color = membrane_color
	flagellum.width = flagellum_width
	flagellum.antialiased = true
	flagellum.closed = false
	flagellum.joint_mode = Line2D.LINE_JOINT_ROUND

	update_shape()
	update_flagellum()


func _process(delta: float) -> void:
	elapsed_time += delta
	_visual_timer -= delta

	flagellum_time += (
		delta * current_activity
	)
	if _visual_timer > 0.0:
		return
	_visual_timer = 1.0 / 30.0
	update_shape()
	update_flagellum()


func update_shape() -> void:
	for i in range(point_count):
		var direction := _shape_directions[i]
		var angle := _shape_angles[i]
		var x := direction.x * body_length
		var taper := 0.85 + 0.15 * direction.x
		var deformation_multiplier := lerpf(
			resting_deformation,
			1.0,
			clampf(current_activity, 0.0, 1.0)
		)
		var wave := sin(
			angle * 3.0
			+ elapsed_time * deformation_speed
		) * deformation * deformation_multiplier

		var y := direction.y * (
			body_width * taper + wave
		)
		_shape_points[i] = Vector2(x, y)

	cytoplasm.polygon = _shape_points
	membrane.points = _shape_points



func update_flagellum() -> void:
	for i in range(flagellum_points + 1):
		var t := float(i) / float(flagellum_points)

		var x := body_length + t * flagellum_length

		var wave := sin(
			t * TAU * flagellum_frequency
			- flagellum_time * flagellum_speed
		)

		var amplitude := (
			flagellum_amplitude
			* t
			* clampf(current_activity, 0.0, 1.5)
		)

		var y := wave * amplitude

		_flagellum_points[i] = Vector2(x, y)

	flagellum.points = _flagellum_points


func set_activity(
	target_activity: float,
	delta: float
) -> void:

	var weight := 1.0 - exp(
		-activity_transition_speed * delta
	)

	current_activity = lerpf(
		current_activity,
		target_activity,
		weight
	)
