extends Node2D

@export_group("Shape") 
@export_range(3, 256, 1) var point_count: int = 128
@export var radius: float = 50.0
@export var deformation: float = 12.0
@export var deformation_speed: float = 1.4

@export_group("Appearance")
@export var cytoplasm_color: Color = Color("#729C76")
@export var membrane_color: Color = Color("#B4D3A1")
@export var membrane_width: float = 3.0

@export_group("Pseudopodia")
@export var pseudopodia_enabled: bool = true
@export var pseudopodia_length: float = 22.0
@export var pseudopodia_width: float = 8.0
@export var pseudopodia_speed: float = 0.8
@export var pseudopodia_turn_speed: float = 1.5

@export_group("Activity")
@export var activity_transition_speed: float = 2.0
@export var resting_deformation: float = 0.25

@onready var cytoplasm: Polygon2D = $Cytoplasm
@onready var membrane: Line2D = $Membrane

var elapsed_time: float = 0.0
var deformation_angle: float = 0.0
var current_activity: float = 1.0
var pseudopodia_time: float = 0.0

func _ready() -> void:
	cytoplasm.color = cytoplasm_color

	membrane.default_color = membrane_color
	membrane.width = membrane_width
	membrane.closed = true
	membrane.antialiased = true
	cytoplasm.antialiased = true

	update_shape()

func _process(delta: float) -> void:
	elapsed_time += delta

	pseudopodia_time += (
		delta
		* current_activity
		* pseudopodia_speed
	)

	update_shape()

func update_shape() -> void:
	var points := PackedVector2Array()
	var time := elapsed_time * deformation_speed

	var pulse := 0.5 + 0.5 * sin(pseudopodia_time)

	for i in range(point_count):
		var angle := TAU * float(i) / float(point_count)

		var wave_a := sin(angle * 3.0 + time)
		var wave_b := sin(angle * 5.0 - time * 0.7)
		var wave_c := sin(angle * 7.0 + time * 0.4)
		var wave_d := sin(angle * 9.0 - time * 0.3)

		var combined_wave := (
			wave_a * 0.45
			+ wave_b * 0.30
			+ wave_c * 0.15
			+ wave_d * 0.10
		)

		var deformation_multiplier := lerpf(
	resting_deformation,
	1.0,
	clampf(current_activity, 0.0, 1.0)
	)

		var current_radius := radius + (combined_wave * deformation * deformation_multiplier )

		if pseudopodia_enabled:
			var relative_angle := (
				angle - deformation_angle
			)

			var forward_weight := pow(
				maxf(0.0, cos(relative_angle)),
				pseudopodia_width
			)

			current_radius += (
				forward_weight
				* pseudopodia_length
				* pulse
				* clampf(current_activity, 0.0, 1.5)
			)

		var point := Vector2.from_angle(angle) * current_radius

		points.append(point)

	cytoplasm.polygon = points
	membrane.points = points
	membrane.width = membrane_width

func set_movement_direction(
	movement_direction: Vector2,
	delta: float
) -> void:

	if movement_direction.is_zero_approx():
		return

	var target_angle := movement_direction.angle()

	var weight := 1.0 - exp(
		-pseudopodia_turn_speed * delta
	)

	deformation_angle = lerp_angle(
		deformation_angle,
		target_angle,
		weight
	)
func get_speed_multiplier() -> float:
	if not pseudopodia_enabled:
		return 1.0

	var pulse := (
		0.5 + 0.5 * sin(
			pseudopodia_time * pseudopodia_speed
		)
	)

	return lerpf(0.4, 1.0, pulse)

func set_activity(target_activity: float, delta: float) -> void:
	var weight := 1.0 - exp(
		-activity_transition_speed * delta
	)

	current_activity = lerpf(
		current_activity,
		target_activity,
		weight
	)
