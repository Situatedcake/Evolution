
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

@export_group("Detailed Organelles")
@export var detailed_mitochondria: bool = false
@export var detailed_vacuoles: bool = false
@export var detailed_structures: bool = false
var chloroplast_level: int = 0
var photoreceptor_level: int = 0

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
var _cristae: Array[PackedVector2Array] = []


func _ready() -> void:
	# Cached folds of the inner mitochondrial membrane, in local coordinates.
	for x: float in [-3.6, -1.2, 1.2, 3.6]:
		var h := sqrt(maxf(0.0, 4.7 * 4.7 - x * x)) * 0.78
		var fold := PackedVector2Array()
		for j in range(13):
			var t := float(j) / 12.0
			fold.append(Vector2(x + 0.68 * sin(t * TAU), lerpf(-h, h, t)))
		_cristae.append(fold)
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


var visual_seed: int = 0

func generate_organelles() -> void:
	var rng := RandomNumberGenerator.new()
	if visual_seed == 0:
		rng.randomize()
	else:
		rng.seed = visual_seed
	mitochondria.clear()
	vacuoles.clear()
	particles.clear()

	for i in range(MAX_MITOCHONDRIA):
		var angle := TAU * float(i) / MAX_MITOCHONDRIA

		mitochondria.append({
			"position": Vector2.from_angle(angle) * 29.0,
			"rotation": angle + PI / 2.0,
			"phase": rng.randf_range(0.0, TAU),
			"visibility": 1.0 if i < target_mitochondria_count else 0.0
		})

	for i in range(MAX_VACUOLES):
		var angle := TAU * float(i) / MAX_VACUOLES + 0.5

		vacuoles.append({
			"position": Vector2.from_angle(angle) * 19.0,
			"radius": rng.randf_range(3.0, 4.5),
			"phase": rng.randf_range(0.0, TAU),
			"visibility": 1.0 if i < target_vacuole_count else 0.0
		})

	for i in range(particle_count):
		var angle := rng.randf_range(0.0, TAU)

		particles.append({
			"position": Vector2.from_angle(angle)
				* rng.randf_range(16.0, 30.0),
			"radius": rng.randf_range(0.5, 1.5),
			"phase": rng.randf_range(0.0, TAU)
		})


func _draw() -> void:
	draw_particles()
	draw_vacuoles()
	if detailed_structures:
		_draw_chloroplasts()
	draw_mitochondria()
	draw_nucleus()
	if detailed_structures:
		_draw_photoreceptor()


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
		if detailed_mitochondria:
			center = _safe_center(center, 8.0)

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

		if detailed_mitochondria:
			_draw_detailed_mitochondrion(visibility)
			continue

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
		if detailed_vacuoles:
			center = _safe_center(center, radius + 1.0)
			_draw_detailed_vacuole(center, radius, phase, visibility)
			continue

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
		if detailed_structures:
			center = _safe_center(center, radius + 1.5)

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


# Only the detailed preview uses these extra vector primitives.
func _safe_center(center: Vector2, margin: float) -> Vector2:
	var body = get_parent()
	if body != null and body.has_method("get_inner_limit"):
		var limit: float = body.get_inner_limit(center.angle(), margin)
		return center.limit_length(limit)
	return center


func _draw_detailed_mitochondrion(opacity: float) -> void:
	var rim := mitochondria_color.lightened(0.42)
	var edge := mitochondria_color.darkened(0.46)
	var matrix := mitochondria_color.darkened(0.12)
	# The calling method already applies the elliptical transform.
	draw_circle(Vector2.ZERO, 7.0, with_opacity(edge, opacity), true, -1.0, true)
	draw_circle(Vector2.ZERO, 6.15, with_opacity(matrix, opacity), true, -1.0, true)
	draw_circle(Vector2(-0.45, -0.5), 5.25, with_opacity(mitochondria_color.lightened(0.10), opacity), true, -1.0, true)
	draw_arc(Vector2.ZERO, 6.7, 0.0, TAU, 48, with_opacity(rim, opacity), 0.65, true)
	draw_arc(Vector2.ZERO, 5.85, 0.0, TAU, 40, with_opacity(edge, opacity * 0.9), 0.48, true)
	for fold in _cristae:
		draw_polyline(fold, with_opacity(edge, opacity), 0.88, true)
		draw_polyline(fold, with_opacity(rim, opacity * 0.72), 0.35, true)
	draw_arc(Vector2.ZERO, 6.85, PI * 1.05, PI * 1.62, 18, with_opacity(Color("#fff0c8"), opacity * 0.75), 0.65, true)


func _draw_detailed_vacuole(center: Vector2, radius: float, phase: float, opacity: float) -> void:
	draw_circle(center, radius, Color(0.35, 0.64, 0.67, 0.23 * opacity), true, -1.0, true)
	draw_circle(center + Vector2(0.12, 0.14) * radius, radius * 0.77, Color(0.09, 0.25, 0.29, 0.33 * opacity), true, -1.0, true)
	draw_arc(center, radius, 0.0, TAU, 40, Color(0.72, 0.95, 0.88, 0.66 * opacity), 0.65, true)
	draw_arc(center, radius * 0.84, 0.0, TAU, 32, Color(0.45, 0.77, 0.75, 0.45 * opacity), 0.4, true)
	draw_arc(center, radius * 0.87, PI * 1.10, PI * 1.56, 12, Color(0.94, 1.0, 0.97, 0.72 * opacity), 0.6, true)
	# Illustrative suspended material, not measured food or a new biological state.
	for i in range(3):
		var a := phase + float(i) * 2.39996323 + elapsed_time * 0.12
		var p := center + Vector2.from_angle(a) * radius * (0.25 + float(i) * 0.15)
		draw_circle(p, radius * 0.09, Color(0.76, 0.86, 0.63, 0.38 * opacity), true, -1.0, true)


func _draw_chloroplasts() -> void:
	for i in range(clampi(chloroplast_level, 0, 5)):
		var angle := TAU * (float(i) + 0.31) / float(chloroplast_level)
		var center := _safe_center(Vector2.from_angle(angle) * 36.0 + get_drift(angle + 1.2), 8.0)
		draw_set_transform(center, angle + PI * 0.5, Vector2(1.0, 0.55))
		draw_circle(Vector2.ZERO, 6.0, Color("#245d43"), true, -1.0, true)
		draw_circle(Vector2(-0.3, -0.4), 5.2, Color("#65b963"), true, -1.0, true)
		for j in range(4):
			var x := -3.3 + float(j) * 2.2
			var h := sqrt(maxf(0.0, 20.25 - x * x))
			draw_line(Vector2(x, -h), Vector2(x, h), Color("#326d46"), 0.9, true)
			draw_line(Vector2(x + 0.35, -h * 0.8), Vector2(x + 0.35, h * 0.8), Color("#b7df8a"), 0.45, true)
		draw_arc(Vector2.ZERO, 5.8, 0.0, TAU, 36, Color("#b4db84"), 0.65, true)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_photoreceptor() -> void:
	if photoreceptor_level <= 0:
		return
	var r := 2.2 + float(photoreceptor_level) * 0.48
	var center := _safe_center(Vector2(35.0, -12.0) + get_drift(1.8), r + 2.0)
	draw_circle(center, r, Color("#b95d42"), true, -1.0, true)
	draw_circle(center - Vector2.ONE * r * 0.13, r * 0.64, Color("#e9a458"), true, -1.0, true)
	draw_circle(center - Vector2.ONE * r * 0.24, r * 0.23, Color("#ffe1a3"), true, -1.0, true)
	draw_arc(center, r, 0.0, TAU, 24, Color("#efc087"), 0.6, true)
