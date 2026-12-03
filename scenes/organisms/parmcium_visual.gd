
extends Node2D


@export_group("Shape")
@export_range(16, 256, 1) var point_count: int = 128
@export var body_length: float = 65.0
@export var body_width: float = 27.0
@export var asymmetry: float = 0.25
@export var oral_groove_depth: float = 14.0
@export var oral_groove_width: float = 0.45
@export var deformation: float = 3.5
@export var deformation_speed: float = 2.0

@export_group("Appearance")
@export var membrane_color: Color = Color("#B4D3D0")
@export var membrane_width: float = 2.0

@export_group("Activity")
@export var activity_transition_speed: float = 4.0
@export var resting_deformation: float = 0.2

@onready var cytoplasm: Polygon2D = $Cytoplasm
@onready var membrane: Line2D = $Membrane

var elapsed_time: float = 0.0
var current_activity: float = 1.0

var body_points := PackedVector2Array()


func _ready() -> void:
	cytoplasm.antialiased = true

	membrane.default_color = membrane_color
	membrane.width = membrane_width
	membrane.closed = true
	membrane.antialiased = true
	membrane.joint_mode = Line2D.LINE_JOINT_ROUND

	update_shape()


func _process(delta: float) -> void:
	elapsed_time += delta

	update_shape()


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


func update_shape() -> void:
	body_points.clear()

	for i in range(point_count):
		var angle := TAU * float(i) / float(point_count)

		body_points.append(
			get_body_point(angle)
		)

	cytoplasm.polygon = body_points
	membrane.points = body_points



func get_body_point(angle: float) -> Vector2:
	var x := cos(angle) * body_length

	var width_multiplier := (
		1.0 + asymmetry * cos(angle)
	)

	var y := (
		sin(angle)
		* body_width
		* width_multiplier
	)

	# Ротовая бороздка
	var groove_center := PI * 0.45

	var angle_difference := wrapf(
		angle - groove_center,
		-PI,
		PI
	)

	var groove := exp(
		-pow(
			angle_difference / oral_groove_width,
			2.0
		)
	)

	y -= groove * oral_groove_depth

	# Активность мембраны
	var deformation_multiplier := lerpf(
		resting_deformation,
		1.0,
		clampf(current_activity, 0.0, 1.0)
	)

	# Две независимые волны деформации
	var wave_a := sin(
		angle * 3.0
		+ elapsed_time * deformation_speed
	)

	var wave_b := sin(
		angle * 5.0
		- elapsed_time * deformation_speed * 0.7
	)

	var combined_wave := (
		wave_a * 0.65
		+ wave_b * 0.35
	)

	var point := Vector2(x, y)

	point += Vector2.from_angle(angle) * (
		combined_wave
		* deformation
		* deformation_multiplier
	)

	return point
