
extends Node2D


@export_group("Nucleus")
@export var nucleus_radius: float = 11.0
@export var nucleus_color: Color = Color("#7783A6")

@export_group("Chloroplasts")
@export_range(2, 20, 2) var chloroplast_count: int = 8
@export var chloroplast_color: Color = Color("#438C42")
@export var chloroplast_length: float = 13.0
@export var chloroplast_width: float = 4.5

@export_group("Stigma")
@export var stigma_radius: float = 4.5
@export var stigma_color: Color = Color("#CE5743")

@export_group("Vacuole")
@export var vacuole_radius: float = 6.0
@export var vacuole_pulse_speed: float = 1.5

@export_group("Mitochondria")
@export var mitochondria_count: int = 3
@export var mitochondria_color: Color = Color("#C5A675")

@export_group("Paramylon")
@export var particle_count: int = 18
@export var particle_color: Color = Color("#D5E4B0")

@export_group("Animation")
@export var drift_speed: float = 0.6
@export var drift_amplitude: float = 1.0

@onready var visual: Node2D = get_parent()

var elapsed_time: float = 0.0

var chloroplasts: Array[Dictionary] = []
var mitochondria: Array[Dictionary] = []
var particles: Array[Dictionary] = []
var _folds := PackedVector2Array()
var _bounds := Rect2()
var _bounds_ready := false
var _redraw_timer := 0.0


func _ready() -> void:
	_folds.resize(24)
	for i in range(_folds.size()):
		var t := float(i) / float(_folds.size() - 1)
		_folds[i] = Vector2(lerpf(-3.5, 3.5, t), sin(t * TAU * 3.0) * 2.0)
	generate_organelles()


func _process(delta: float) -> void:
	elapsed_time += delta
	_redraw_timer -= delta
	var body_scale := Vector2(float(visual.get("body_length")) / 65.0,
		float(visual.get("body_width")) / 24.0)
	var bounds := Rect2(Vector2(-75.0, -38.0) * body_scale, Vector2(160.0, 76.0) * body_scale)
	if not _bounds_ready or bounds != _bounds:
		_bounds = bounds
		_bounds_ready = true
		queue_redraw()
	elif drift_amplitude > 0.0 and _redraw_timer <= 0.0:
		_redraw_timer = 1.0 / 30.0
		queue_redraw()


func generate_organelles() -> void:
	chloroplasts.clear()
	mitochondria.clear()
	particles.clear()

	# Хлоропласты вдоль тела
	for i in range(chloroplast_count):
		var side := -1.0 if i % 2 == 0 else 1.0

		var pair_index := floori(float(i) / 2.0)
		var pair_count := ceili(
			float(chloroplast_count) / 2.0
		)

		var t := float(pair_index) / float(
			maxi(pair_count - 1, 1)
		)

		var x := lerpf(-30.0, 30.0, t)

		var normalized_x := x / 65.0

		var local_width := (
			24.0
			* sqrt(maxf(0.0, 1.0 - normalized_x * normalized_x))
			* (0.85 + 0.15 * normalized_x)
		)

		var y := side * local_width * 0.45

		var pos := Vector2(x, y)

		chloroplasts.append({
			"position": pos,
			"rotation": randf_range(-0.2, 0.2),
			"phase": randf_range(0.0, TAU)
		})

	# Митохондрии
	for i in range(mitochondria_count):
		mitochondria.append({
			"position": Vector2(
				randf_range(-36.0, 20.0),
				randf_range(-5.0, 5.0)
			),
			"rotation": randf_range(-0.5, 0.5),
			"phase": randf_range(0.0, TAU)
		})

	# Запасающие гранулы
	for i in range(particle_count):
		particles.append({
			"position": Vector2(
				randf_range(-40.0, 38.0),
				randf_range(-8.0, 8.0)
			),
			"radius": randf_range(0.8, 2.2),
			"phase": randf_range(0.0, TAU)
		})


func get_drift(phase: float) -> Vector2:
	var time := elapsed_time * drift_speed

	return Vector2(
		sin(time + phase),
		cos(time * 0.7 + phase)
	) * drift_amplitude


func _draw() -> void:
	# Подстраиваем органеллы под размеры тела
	var body_scale := Vector2(
		float(visual.get("body_length")) / 65.0,
		float(visual.get("body_width")) / 24.0
	)

	draw_particles(body_scale)
	draw_chloroplasts(body_scale)
	draw_mitochondria(body_scale)
	draw_nucleus(body_scale)
	draw_vacuole(body_scale)
	draw_stigma(body_scale)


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


func draw_chloroplasts(body_scale: Vector2) -> void:
	for chloroplast in chloroplasts:
		var center: Vector2 = (
			chloroplast["position"]
			+ get_drift(chloroplast["phase"])
		) * body_scale

		var angle: float = chloroplast["rotation"]

		draw_set_transform(
			center,
			angle,
			Vector2(
				chloroplast_length / chloroplast_width,
				1.0
			) * body_scale
		)

		draw_circle(
			Vector2.ZERO,
			chloroplast_width,
			chloroplast_color,
			true,
			-1.0,
			true
		)

		draw_arc(
			Vector2.ZERO,
			chloroplast_width,
			0.0,
			TAU,
			32,
			Color("#9BC579"),
			0.6,
			true
		)

		# Внутренние полосы хлоропласта
		for offset in [-1.4, 0.0, 1.4]:
			draw_line(
				Vector2(-2.8, offset),
				Vector2(2.8, offset),
				Color("#B1D78B80"),
				0.5,
				true
			)

	draw_set_transform(Vector2.ZERO)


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
			5.0,
			mitochondria_color,
			true,
			-1.0,
			true
		)

		draw_polyline(
			_folds,
			Color("#80633E"),
			0.8,
			true
		)

	draw_set_transform(Vector2.ZERO)


func draw_nucleus(body_scale: Vector2) -> void:
	var center := (
		Vector2(-5.0, 0.0) + get_drift(0.0)
	) * body_scale

	draw_set_transform(
		center,
		0.0,
		Vector2(1.15, 1.0) * body_scale
	)

	draw_circle(
		Vector2.ZERO,
		nucleus_radius,
		nucleus_color,
		true,
		-1.0,
		true
	)

	draw_arc(
		Vector2.ZERO,
		nucleus_radius,
		0.0,
		TAU,
		48,
		Color("#ABB8D2"),
		1.0,
		true
	)

	# Ядрышко
	draw_circle(
		Vector2(2.0, -1.0),
		nucleus_radius * 0.4,
		Color("#505C80"),
		true,
		-1.0,
		true
	)

	draw_set_transform(Vector2.ZERO)


func draw_vacuole(body_scale: Vector2) -> void:
	var center := Vector2(43.0, -5.0) * body_scale

	var pulse := (
		0.5 + 0.5 * sin(
			elapsed_time * vacuole_pulse_speed
		)
	)

	var radius := vacuole_radius * lerpf(
		0.65,
		1.0,
		pulse
	)

	radius *= minf(body_scale.x, body_scale.y)

	draw_circle(
		center,
		radius,
		Color("#B5E5EF40"),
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
		Color("#B5E5EFB0"),
		0.8,
		true
	)


func draw_stigma(body_scale: Vector2) -> void:
	var center := Vector2(44.0, 6.0) * body_scale

	var radius := stigma_radius * minf(
		body_scale.x,
		body_scale.y
	)

	draw_circle(
		center,
		radius,
		stigma_color,
		true,
		-1.0,
		true
	)

	draw_circle(
		center + Vector2(-1.0, -1.0) * body_scale,
		radius * 0.4,
		Color("#F19A62"),
		true,
		-1.0,
		true
	)
