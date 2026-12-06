
extends Node2D


@export_group("Nucleus")
@export var macronucleus_radius: float = 11.0
@export var micronucleus_radius: float = 3.5
@export var nucleus_color: Color = Color("#8586AA")

@export_group("Contractile Vacuoles")
@export var contractile_radius: float = 5.0
@export var canal_count: int = 7
@export var canal_length: float = 11.0
@export var contraction_speed: float = 1.2
@export var contractile_color: Color = Color("#BDE3E5")

@export_group("Food Vacuoles")
@export var food_vacuole_count: int = 5
@export var food_vacuole_radius: float = 5.0
@export var circulation_speed: float = 0.12
@export var food_vacuole_color: Color = Color("#D1D8AC")

@export_group("Mitochondria")
@export var mitochondria_count: int = 4
@export var mitochondria_color: Color = Color("#C5A675")

@export_group("Cytoplasm")
@export var particle_count: int = 35
@export var particle_color: Color = Color("#E4E4C5")
@export var drift_speed: float = 0.5
@export var drift_amplitude: float = 0.6

@onready var visual: Node2D = get_parent()

var elapsed_time: float = 0.0

var food_vacuoles: Array[Dictionary] = []
var mitochondria: Array[Dictionary] = []
var particles: Array[Dictionary] = []
var _redraw_timer := 0.0
var _mitochondrial_folds := PackedVector2Array()
var _macronucleus_local_points := PackedVector2Array()
var _macronucleus_points := PackedVector2Array()


func _ready() -> void:
	_macronucleus_local_points.resize(64)
	_macronucleus_points.resize(65)
	for i in range(_macronucleus_local_points.size()):
		var angle := TAU * float(i) / float(_macronucleus_local_points.size())
		var x := cos(angle) * macronucleus_radius * 1.45
		var y := sin(angle) * macronucleus_radius * 0.7 - cos(angle * 2.0) * 2.5
		_macronucleus_local_points[i] = Vector2(x, y)
	_mitochondrial_folds.resize(24)
	for i in range(_mitochondrial_folds.size()):
		var t := float(i) / float(_mitochondrial_folds.size() - 1)
		_mitochondrial_folds[i] = Vector2(lerpf(-3.2, 3.2, t), sin(t * TAU * 3.0) * 1.8)
	generate_organelles()


func _process(delta: float) -> void:
	elapsed_time += delta
	_redraw_timer -= delta
	if _redraw_timer <= 0.0:
		_redraw_timer = 1.0 / 30.0
		queue_redraw()


func generate_organelles() -> void:
	food_vacuoles.clear()
	mitochondria.clear()
	particles.clear()

	for i in range(food_vacuole_count):
		food_vacuoles.append({
			"phase": TAU * float(i) / float(food_vacuole_count),
			"radius": food_vacuole_radius * randf_range(0.7, 1.0)
		})

	for i in range(mitochondria_count):
		var angle := TAU * float(i) / float(mitochondria_count)

		mitochondria.append({
			"position": Vector2(
				cos(angle) * 28.0,
				sin(angle) * 12.0
			),
			"rotation": randf_range(-0.4, 0.4),
			"phase": randf_range(0.0, TAU)
		})

	for i in range(particle_count):
		var angle := randf_range(0.0, TAU)
		var distance := sqrt(randf())

		particles.append({
			"position": Vector2(
				cos(angle) * 43.0,
				sin(angle) * 14.0
			) * distance,
			"radius": randf_range(0.5, 1.5),
			"phase": randf_range(0.0, TAU)
		})


func get_drift(phase: float) -> Vector2:
	var time := elapsed_time * drift_speed

	return Vector2(
		sin(time + phase),
		cos(time * 0.7 + phase)
	) * drift_amplitude


func _draw() -> void:
	var body_scale := Vector2(
		float(visual.get("body_length")) / 65.0,
		float(visual.get("body_width")) / 27.0
	)

	draw_particles(body_scale)
	draw_mitochondria(body_scale)
	draw_food_vacuoles(body_scale)

	draw_contractile_vacuole(
		Vector2(-40.0, 0.0),
		0.0,
		body_scale
	)

	draw_contractile_vacuole(
		Vector2(40.0, 0.0),
		PI,
		body_scale
	)

	draw_macronucleus(body_scale)
	draw_micronucleus(body_scale)


func draw_particles(body_scale: Vector2) -> void:
	for particle in particles:
		var center: Vector2 = (
			particle["position"]
			+ get_drift(particle["phase"])
		) * body_scale

		var radius: float = particle["radius"]

		draw_circle(
			center,
			radius * minf(body_scale.x, body_scale.y),
			Color(particle_color, 0.45),
			true,
			-1.0,
			true
		)


func draw_macronucleus(body_scale: Vector2) -> void:
	var center := (
		Vector2(-4.0, -2.0) + get_drift(0.0)
	) * body_scale

	for i in range(_macronucleus_local_points.size()):
		_macronucleus_points[i] = center + _macronucleus_local_points[i] * body_scale
	_macronucleus_points[64] = _macronucleus_points[0]
	draw_colored_polygon(_macronucleus_points, nucleus_color)
	draw_polyline(
		_macronucleus_points,
		Color("#B9BAD4"),
		0.9,
		true
	)


func draw_micronucleus(body_scale: Vector2) -> void:
	var center := (
		Vector2(9.0, -9.0) + get_drift(1.0)
	) * body_scale

	var radius := micronucleus_radius * minf(
		body_scale.x,
		body_scale.y
	)

	draw_circle(
		center,
		radius,
		Color("#68698C"),
		true,
		-1.0,
		true
	)

	draw_arc(
		center,
		radius,
		0.0,
		TAU,
		32,
		Color("#B9BAD4"),
		0.7,
		true
	)


func draw_contractile_vacuole(
	base_position: Vector2,
	phase: float,
	body_scale: Vector2
) -> void:

	var pulse := (
		0.5 + 0.5 * sin(
			elapsed_time * contraction_speed + phase
		)
	)

	var radius := contractile_radius * lerpf(
		0.4,
		1.0,
		pulse
	)

	draw_set_transform(
		base_position * body_scale,
		0.0,
		body_scale
	)

	# Радиальные собирательные каналы
	for i in range(canal_count):
		var angle := TAU * float(i) / float(canal_count)
		var direction := Vector2.from_angle(angle)

		var length := canal_length * lerpf(
			0.8,
			1.0,
			pulse
		)

		draw_line(
			direction * radius * 0.7,
			direction * length,
			Color(contractile_color, 0.65),
			1.2,
			true
		)

	# Центральная вакуоль
	draw_circle(
		Vector2.ZERO,
		radius,
		Color(contractile_color, 0.35),
		true,
		-1.0,
		true
	)

	draw_arc(
		Vector2.ZERO,
		radius,
		0.0,
		TAU,
		32,
		contractile_color,
		0.8,
		true
	)

	draw_set_transform(Vector2.ZERO)


func draw_food_vacuoles(body_scale: Vector2) -> void:
	for vacuole in food_vacuoles:
		var phase: float = vacuole["phase"]

		var angle := (
			elapsed_time * circulation_speed + phase
		)

		var center := Vector2(
			cos(angle) * 28.0,
			sin(angle) * 9.0
		) * body_scale

		var radius: float = vacuole["radius"]
		radius *= minf(body_scale.x, body_scale.y)

		draw_circle(
			center,
			radius,
			Color(food_vacuole_color, 0.35),
			true,
			-1.0,
			true
		)

		draw_arc(
			center,
			radius,
			0.0,
			TAU,
			32,
			Color(food_vacuole_color, 0.8),
			0.7,
			true
		)

		# Содержимое пищеварительной вакуоли
		draw_circle(
			center + Vector2(1.0, -1.0),
			radius * 0.35,
			Color("#9BA778"),
			true,
			-1.0,
			true
		)


func draw_mitochondria(body_scale: Vector2) -> void:
	for mitochondrion in mitochondria:
		var center: Vector2 = (
			mitochondrion["position"]
			+ get_drift(mitochondrion["phase"])
		) * body_scale

		draw_set_transform(
			center,
			mitochondrion["rotation"],
			Vector2(1.0, 0.45) * body_scale
		)

		draw_circle(
			Vector2.ZERO,
			4.5,
			mitochondria_color,
			true,
			-1.0,
			true
		)

		draw_polyline(
			_mitochondrial_folds,
			Color("#80633E"),
			0.7,
			true
		)

	draw_set_transform(Vector2.ZERO)
