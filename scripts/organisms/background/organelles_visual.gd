
extends Node2D


@export_group("Nucleus")
@export var nucleus_radius: float = 13.0
@export var nucleus_color: Color = Color("#7783A6")

@export_group("Detailed Nucleus")
@export var detailed_nucleus: bool = false
@export_range(0.0, 1.0, 0.05) var chromatin_opacity: float = 0.45
@export_range(0.0, 1.0, 0.05) var nucleus_highlight: float = 0.7
@export_range(0, 32, 1) var nuclear_pore_count: int = 20
@export_range(0, 80, 1) var chromatin_count: int = 48

@export_group("Mitochondria")
@export_range(0, 20, 1) var mitochondria_count: int = 4
@export var mitochondria_color: Color = Color("#C5A675")

@export_group("Vacuoles")
@export_range(0, 20, 1) var vacuole_count: int = 3

@export_group("Cytoplasm")
@export_range(0, 100, 1) var particle_count: int = 24

@export_group("Animation")
@export var drift_speed: float = 0.6
@export var drift_amplitude: float = 2.0

@export_group("Dynamic Organelles")
@export var organelle_transition_speed: float = 6.0

const MAX_MITOCHONDRIA: int = 8
const MAX_VACUOLES: int = 6


var mitochondria: Array[Dictionary] = []
var vacuoles: Array[Dictionary] = []
var particles: Array[Dictionary] = []

var target_mitochondria_count: int = 4
var target_vacuole_count: int = 3

var elapsed_time: float = 0.0
var _mitochondrial_folds := PackedVector2Array()
var _redraw_timer := 0.0


func _ready() -> void:
	_mitochondrial_folds.resize(21)
	for i in range(_mitochondrial_folds.size()):
		var x := -5.0 + float(i) * 0.5
		_mitochondrial_folds[i] = Vector2(x, sin(x * 2.0) * 2.0)
	target_mitochondria_count = clampi(
		mitochondria_count, 0, MAX_MITOCHONDRIA
	)

	target_vacuole_count = clampi(
		vacuole_count, 0, MAX_VACUOLES
	)

	generate_organelles()


func _process(delta: float) -> void:
	elapsed_time += delta
	_redraw_timer -= delta

	update_organelle_visibility(
		mitochondria,
		target_mitochondria_count,
		delta
	)

	update_organelle_visibility(
		vacuoles,
		target_vacuole_count,
		delta
	)

	if _redraw_timer <= 0.0:
		_redraw_timer = 1.0 / 30.0
		queue_redraw()


func generate_organelles() -> void:
	mitochondria.clear()
	vacuoles.clear()
	particles.clear()

	for i in range(MAX_MITOCHONDRIA):
		var angle := TAU * float(i) / MAX_MITOCHONDRIA

		mitochondria.append({
			"position": Vector2.from_angle(angle) * 29.0,
			"rotation": angle + PI / 2.0,
			"phase": randf_range(0.0, TAU),
			"visibility": 1.0 if i < target_mitochondria_count else 0.0
		})

	for i in range(MAX_VACUOLES):
		var angle := TAU * float(i) / MAX_VACUOLES + 0.5

		vacuoles.append({
			"position": Vector2.from_angle(angle) * 19.0,
			"radius": randf_range(3.0, 4.5),
			"phase": randf_range(0.0, TAU),
			"visibility": 1.0 if i < target_vacuole_count else 0.0
		})

	for i in range(particle_count):
		var angle := randf_range(0.0, TAU)

		particles.append({
			"position": Vector2.from_angle(angle)
				* randf_range(16.0, 30.0),
			"radius": randf_range(0.5, 1.5),
			"phase": randf_range(0.0, TAU)
		})


func _draw() -> void:
	draw_particles()
	draw_vacuoles()
	draw_mitochondria()
	draw_nucleus()


func get_drift(phase: float) -> Vector2:
	var time := elapsed_time * drift_speed

	return Vector2(
		sin(time + phase),
		cos(time * 0.8 + phase)
	) * drift_amplitude


func draw_nucleus() -> void:
	var center := Vector2(-4.0, 0.0) + get_drift(0.0)

	if detailed_nucleus:
		draw_detailed_nucleus(center)
		return

	# Основная оболочка ядра
	draw_circle(
		center,
		nucleus_radius,
		nucleus_color,
		true,
		-1.0,
		true
	)

	# Внутренний объём
	draw_circle(
		center + Vector2(-2.0, -2.0),
		nucleus_radius * 0.8,
		nucleus_color.lightened(0.12),
		true,
		-1.0,
		true
	)

	# Контур ядра
	draw_arc(
		center,
		nucleus_radius,
		0.0,
		TAU,
		48,
		nucleus_color.lightened(0.4),
		1.2,
		true
	)

	# Ядрышко
	draw_circle(
		center + Vector2(2.0, 1.0),
		nucleus_radius * 0.32,
		nucleus_color.darkened(0.35),
		true,
		-1.0,
		true
	)


# Detailed mode is opt-in. The menu retains the original inexpensive drawing.
# All offsets are relative to the drifting nucleus; no random calls per frame.
func draw_detailed_nucleus(center: Vector2) -> void:
	var r := maxf(nucleus_radius, 1.0)
	var edge := nucleus_color.darkened(0.40)
	var inner_radius := r * 0.88
	var nucleolus_center := center + Vector2(0.16, 0.10) * r
	var nucleolus_radius := r * 0.31

	# Nuclear envelope and nucleoplasm.
	draw_circle(center, r, edge, true, -1.0, true)
	_draw_nucleus_volume(
		center, inner_radius,
		nucleus_color.darkened(0.23),
		nucleus_color.lightened(0.27), 24
	)

	# Stylized chromatin granules with a stable spatial pattern.
	for i in range(chromatin_count):
		var fraction := (float(i) + 0.5) / maxf(float(chromatin_count), 1.0)
		var angle := float(i) * 2.39996323
		var offset := Vector2.from_angle(angle) * sqrt(fraction) * inner_radius * 0.89
		var position_in_nucleus := center + offset
		var dot_radius := r * (0.023 + float(i % 4) * 0.010)
		if position_in_nucleus.distance_to(nucleolus_center) < nucleolus_radius + dot_radius + r * 0.035:
			continue
		var tint := nucleus_color.darkened(0.43)
		if i % 3 == 0:
			tint = nucleus_color.lightened(0.55)
		draw_circle(position_in_nucleus, dot_radius,
			with_opacity(tint, chromatin_opacity * (0.65 + float(i % 3) * 0.15)),
			true, -1.0, true)

	# Inner and outer envelope contours.
	draw_arc(center, inner_radius, 0.0, TAU, 64,
		with_opacity(nucleus_color.lightened(0.32), 0.85), r * 0.045, true)
	draw_arc(center, r, 0.0, TAU, 64,
		nucleus_color.lightened(0.45), r * 0.065, true)

	# Schematic pores, sized to remain between the two envelope contours.
	for i in range(nuclear_pore_count):
		var angle := TAU * float(i) / maxf(float(nuclear_pore_count), 1.0)
		var pore_center := center + Vector2.from_angle(angle) * r * 0.94
		draw_circle(pore_center, r * 0.033,
			nucleus_color.lightened(0.40), true, -1.0, true)
		draw_circle(pore_center, r * 0.020, edge, true, -1.0, true)

	# Light catches only the upper-left part of the envelope.
	if nucleus_highlight > 0.0:
		draw_arc(center, r * 0.985, PI * 1.07, PI * 1.63, 24,
			with_opacity(Color("#E3EDFF"), nucleus_highlight), r * 0.078, true)

	# The nucleolus is dense, with a soft volume and tiny internal granules.
	# Its edge is not a second nuclear membrane.
	_draw_nucleus_volume(
		nucleolus_center, nucleolus_radius,
		nucleus_color.darkened(0.58),
		nucleus_color.darkened(0.12), 16
	)
	for i in range(14):
		var fraction := (float(i) + 0.5) / 14.0
		var offset := Vector2.from_angle(float(i) * 2.39996323 + 0.4) * sqrt(fraction) * nucleolus_radius * 0.77
		var tint := nucleus_color.lightened(0.18) if i % 2 == 0 else nucleus_color.darkened(0.67)
		draw_circle(nucleolus_center + offset, r * (0.017 + float(i % 3) * 0.007),
			with_opacity(tint, 0.35), true, -1.0, true)


# Small nested vector discs approximate a soft off-center light gradient.
# The center shift is smaller than the radius reduction, so no disc protrudes.
func _draw_nucleus_volume(center: Vector2, radius: float, edge: Color, light: Color, steps: int) -> void:
	for i in range(steps):
		var t := float(i) / float(steps)
		var shade := pow(t, 0.75)
		var offset := Vector2(-0.15, -0.19) * radius * t
		draw_circle(center + offset, radius * (1.0 - t),
			edge.lerp(light, shade), true, -1.0, true)


func draw_mitochondria() -> void:
	for item in mitochondria:
		var visibility := float(item["visibility"])

		if visibility <= 0.001:
			continue

		var center: Vector2 = item["position"]
		var phase: float = item["phase"]
		var angle: float = item["rotation"]

		center += get_drift(phase)

		angle += sin(
			elapsed_time * 0.4 + phase
		) * 0.2

		var visual_scale := lerpf(
			0.4, 1.0, visibility
		)

		draw_set_transform(
			center,
			angle,
			Vector2(1.0, 0.48) * visual_scale
		)

		draw_circle(
			Vector2.ZERO,
			7.0,
			with_opacity(mitochondria_color, visibility),
			true,
			-1.0,
			true
		)

		draw_arc(
			Vector2.ZERO,
			7.0,
			0.0,
			TAU,
			32,
			with_opacity(
				mitochondria_color.lightened(0.3),
				visibility
			),
			1.0,
			true
		)

		draw_polyline(
			_mitochondrial_folds,
			with_opacity(
				mitochondria_color.darkened(0.4),
				visibility
			),
			1.3,
			true
		)

	draw_set_transform(
		Vector2.ZERO,
		0.0,
		Vector2.ONE
	)


func draw_vacuoles() -> void:
	for item in vacuoles:
		var visibility := float(item["visibility"])

		if visibility <= 0.001:
			continue

		var center: Vector2 = item["position"]
		var phase: float = item["phase"]
		var radius: float = item["radius"]

		center += get_drift(phase)
		radius *= lerpf(0.4, 1.0, visibility)

		draw_circle(
			center,
			radius,
			Color(0.75, 0.9, 0.8, 0.2 * visibility),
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
			Color(0.8, 0.95, 0.85, 0.65 * visibility),
			0.8,
			true
		)

		draw_circle(
			center - Vector2.ONE * radius * 0.3,
			radius * 0.2,
			Color(1.0, 1.0, 1.0, 0.4 * visibility),
			true,
			-1.0,
			true
		)

func draw_particles() -> void:
	for item in particles:
		var center: Vector2 = item["position"]
		var phase: float = item["phase"]
		var radius: float = item["radius"]

		center += get_drift(phase)

		draw_circle(
			center,
			radius,
			Color(0.9, 1.0, 0.8, 0.25),
			true,
			-1.0,
			true
		)

func set_organelle_counts(
	new_mitochondria_count: int,
	new_vacuole_count: int
) -> void:

	target_mitochondria_count = clampi(
		new_mitochondria_count,
		0,
		MAX_MITOCHONDRIA
	)

	target_vacuole_count = clampi(
		new_vacuole_count,
		0,
		MAX_VACUOLES
	)
func update_organelle_visibility(
	items: Array[Dictionary],
	target_count: int,
	delta: float
) -> void:

	for i in range(items.size()):
		var target := 1.0 if i < target_count else 0.0
		var current := float(items[i]["visibility"])

		items[i]["visibility"] = move_toward(
			current,
			target,
			organelle_transition_speed * delta
		)
		
func with_opacity(color: Color, opacity: float) -> Color:
	return Color(
		color.r,
		color.g,
		color.b,
		color.a * opacity
	)
