extends Node2D

const DETAIL_CYTOPLASM_SHADER = preload("res://assets/shaders/cytoplasm_detail.gdshader")

@export_group("Shape") 
@export_range(3, 256, 1) var point_count: int = 128
@export var radius: float = 50.0
@export var deformation: float = 12.0
@export var deformation_speed: float = 1.4

@export_group("Appearance")
@export var cytoplasm_color: Color = Color("#729C76")
@export var membrane_color: Color = Color("#B4D3A1")
@export var membrane_width: float = 3.0

@export_group("Detailed Membrane")
@export var detailed_membrane: bool = false
@export_range(48, 256, 1) var detail_point_count: int = 96
@export_range(0.6, 2.5, 0.05) var inner_spacing: float = 1.15
@export_range(0.0, 1.0, 0.05) var inner_opacity: float = 0.55
@export_range(0.0, 1.0, 0.05) var highlight_opacity: float = 0.7

@export_group("Detailed Cytoplasm")
@export var detailed_cytoplasm: bool = false
@export_range(0.0, 0.3, 0.01) var cytoplasm_texture_strength: float = 0.10
@export_range(0.0, 0.15, 0.005) var cytoplasm_grain_strength: float = 0.045
@export_range(0.0, 1.0, 0.01) var cytoplasm_flow_speed: float = 0.12
@export_range(0.0, 0.5, 0.01) var cytoplasm_light_strength: float = 0.20

@export_group("Pseudopodia")
@export var pseudopodia_enabled: bool = true
@export var pseudopodia_length: float = 22.0
@export var pseudopodia_width: float = 8.0
@export var pseudopodia_speed: float = 0.8
@export var pseudopodia_turn_speed: float = 1.5

@export_group("Detailed Structures")
@export var detailed_structures: bool = false
var pseudopodia_level: int = 1
var flagella_level: int = 0
var cilia_level: int = 0
var protective_shell_level: int = 0

@export_group("Activity")
@export var activity_transition_speed: float = 2.0
@export var resting_deformation: float = 0.25

@onready var cytoplasm: Polygon2D = $Cytoplasm
@onready var membrane: Line2D = $Membrane

var elapsed_time: float = 0.0
var deformation_angle: float = 0.0
var current_activity: float = 1.0
var pseudopodia_time: float = 0.0
var _points := PackedVector2Array()
var _directions := PackedVector2Array()
var _angles := PackedFloat32Array()
var _visual_timer := 0.0
var _inner_points := PackedVector2Array()
var _highlight_points := PackedVector2Array()
var _inner_membrane: Line2D
var _membrane_highlight: Line2D
var _highlight_gradient: Gradient
var _last_highlight_opacity: float = -1.0

var _original_cytoplasm_material: Material
var _detail_cytoplasm_material: ShaderMaterial
var _structure_drawn: bool = false

func _ready() -> void:
	_original_cytoplasm_material = cytoplasm.material
	cytoplasm.color = cytoplasm_color

	membrane.default_color = membrane_color
	membrane.width = membrane_width
	membrane.closed = true
	membrane.antialiased = true
	cytoplasm.antialiased = true

	update_shape()

func _process(delta: float) -> void:
	elapsed_time += delta
	_visual_timer -= delta

	pseudopodia_time += (
		delta
		* current_activity
		* pseudopodia_speed
	)

	if _visual_timer <= 0.0:
		_visual_timer = 1.0 / 30.0
		update_shape()

# Keeps the original low-cost contour for the menu. The editor can
# enable detailed_membrane without changing the shared scene.
func _ensure_shape_buffers() -> void:
	var count := clampi(point_count, 3, 256)
	if detailed_membrane:
		count = maxi(count, clampi(detail_point_count, 48, 256))
	if _points.size() == count:
		return
	_points.resize(count)
	_directions.resize(count)
	_angles.resize(count)
	_inner_points.resize(count)
	for i in range(count):
		var angle := TAU * float(i) / float(count)
		_angles[i] = angle
		_directions[i] = Vector2(cos(angle), sin(angle))


func _ensure_detail_lines() -> void:
	if is_instance_valid(_inner_membrane):
		return

	_inner_membrane = Line2D.new()
	_inner_membrane.name = "InnerMembrane"
	_inner_membrane.closed = true
	_inner_membrane.antialiased = true
	_inner_membrane.joint_mode = Line2D.LINE_JOINT_ROUND
	add_child(_inner_membrane)
	move_child(_inner_membrane, membrane.get_index())

	_membrane_highlight = Line2D.new()
	_membrane_highlight.name = "MembraneHighlight"
	_membrane_highlight.antialiased = true
	_membrane_highlight.joint_mode = Line2D.LINE_JOINT_ROUND
	_membrane_highlight.begin_cap_mode = Line2D.LINE_CAP_ROUND
	_membrane_highlight.end_cap_mode = Line2D.LINE_CAP_ROUND
	add_child(_membrane_highlight)
	move_child(_membrane_highlight, membrane.get_index() + 1)

	_highlight_gradient = Gradient.new()
	_highlight_gradient.add_point(0.32, Color.WHITE)
	_highlight_gradient.add_point(0.68, Color.WHITE)
	_membrane_highlight.gradient = _highlight_gradient
	_last_highlight_opacity = -1.0


func _update_membrane_details() -> void:
	if not detailed_membrane:
		membrane.joint_mode = Line2D.LINE_JOINT_SHARP
		if is_instance_valid(_inner_membrane):
			_inner_membrane.hide()
			_membrane_highlight.hide()
		return

	_ensure_detail_lines()
	_inner_membrane.show()
	_membrane_highlight.show()
	membrane.joint_mode = Line2D.LINE_JOINT_ROUND

	var count := _points.size()
	var inset := maxf(1.6, membrane_width * inner_spacing)
	for i in range(count):
		# Offset the inner outline radially so it stays inside the
		# animated, star-shaped membrane even at strong deformation.
		var inner_radius := maxf(_points[i].length() * 0.65,
			_points[i].length() - inset)
		_inner_points[i] = _directions[i] * inner_radius

	var inner_color := membrane_color.lerp(cytoplasm_color, 0.35)
	inner_color.a = membrane_color.a * inner_opacity
	_inner_membrane.default_color = inner_color
	_inner_membrane.width = maxf(0.55, membrane_width * 0.32)
	_inner_membrane.points = _inner_points

	# Short soft highlight across the upper-left arc (local space).
	var first := floori(float(count) * 0.52)
	var last := floori(float(count) * 0.82)
	_highlight_points.resize(last - first + 1)
	for i in range(first, last + 1):
		_highlight_points[i - first] = _points[i]
	_membrane_highlight.points = _highlight_points
	_membrane_highlight.width = maxf(0.65, membrane_width * 0.48)

	if not is_equal_approx(_last_highlight_opacity, highlight_opacity):
		var light := Color(0.93, 1.0, 0.92, highlight_opacity)
		var transparent_light := Color(light.r, light.g, light.b, 0.0)
		_highlight_gradient.set_color(0, transparent_light)
		_highlight_gradient.set_color(1, light)
		_highlight_gradient.set_color(2, light)
		_highlight_gradient.set_color(3, transparent_light)
		_last_highlight_opacity = highlight_opacity


func _update_cytoplasm_details() -> void:
	if not detailed_cytoplasm:
		if _detail_cytoplasm_material != null and cytoplasm.material == _detail_cytoplasm_material:
			cytoplasm.material = _original_cytoplasm_material
		return

	if _detail_cytoplasm_material == null:
		_detail_cytoplasm_material = ShaderMaterial.new()
		_detail_cytoplasm_material.shader = DETAIL_CYTOPLASM_SHADER
		# Retain the colors of the scene's original material.
		var original := _original_cytoplasm_material as ShaderMaterial
		if original != null and original.shader != null:
			for parameter in ["center_color", "edge_color"]:
				var original_value = original.get_shader_parameter(parameter)
				if original_value is Color:
					_detail_cytoplasm_material.set_shader_parameter(parameter, original_value)

	if cytoplasm.material != _detail_cytoplasm_material:
		cytoplasm.material = _detail_cytoplasm_material

	# The clock advances only while this visual node is processing.
	# Each detailed cell owns its material; no shared menu material is modified.
	_detail_cytoplasm_material.set_shader_parameter("animation_time", elapsed_time)
	_detail_cytoplasm_material.set_shader_parameter("cell_radius", radius)
	_detail_cytoplasm_material.set_shader_parameter("texture_strength", cytoplasm_texture_strength)
	_detail_cytoplasm_material.set_shader_parameter("grain_strength", cytoplasm_grain_strength)
	_detail_cytoplasm_material.set_shader_parameter("flow_speed", cytoplasm_flow_speed)
	_detail_cytoplasm_material.set_shader_parameter("light_strength", cytoplasm_light_strength)


func update_shape() -> void:
	_ensure_shape_buffers()
	var time := elapsed_time * deformation_speed
	var pulse := 0.5 + 0.5 * sin(pseudopodia_time)
	var deformation_multiplier := lerpf(
		resting_deformation,
		1.0,
		clampf(current_activity, 0.0, 1.0)
	)

	for i in range(_points.size()):
		var direction := _directions[i]
		var angle := _angles[i]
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
		var current_radius := radius + combined_wave * deformation * deformation_multiplier

		if pseudopodia_enabled:
			var relative_angle := angle - deformation_angle
			var forward_weight := pow(
				maxf(0.0, cos(relative_angle)),
				pseudopodia_width
			)
			current_radius += (
				forward_weight
				* pseudopodia_length
				* (0.75 + 0.15 * float(pseudopodia_level) if detailed_structures else 1.0)
				* pulse
				* clampf(current_activity, 0.0, 1.5)
			)

		_points[i] = direction * current_radius

	cytoplasm.polygon = _points
	membrane.points = _points
	membrane.width = membrane_width
	membrane.default_color = membrane_color
	_update_membrane_details()
	_update_cytoplasm_details()
	if detailed_structures or _structure_drawn:
		queue_redraw()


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


# Read-only projection of actual structural levels; never changes the genome.
func set_visual_genome(source: OrganismGenome) -> void:
	pseudopodia_level = clampi(source.get_structure_level("pseudopodia"), 0, 5)
	pseudopodia_enabled = pseudopodia_level > 0
	flagella_level = clampi(source.get_structure_level("flagella"), 0, 5)
	cilia_level = clampi(source.get_structure_level("cilia"), 0, 5)
	protective_shell_level = clampi(source.get_structure_level("protective_shell"), 0, 5)
	var organelles = $Organelles
	organelles.chloroplast_level = clampi(source.get_structure_level("chloroplasts"), 0, 5)
	organelles.photoreceptor_level = clampi(source.get_structure_level("photoreceptor"), 0, 5)
	update_shape()
	organelles.queue_redraw()


# Conservative interior radius, sampled from the actual deforming contour.
func get_inner_limit(angle: float, margin: float) -> float:
	if _points.is_empty():
		return maxf(0.0, radius - margin)
	var f := fposmod(angle, TAU) / TAU * float(_points.size())
	var i := floori(f) % _points.size()
	var j := (i + 1) % _points.size()
	return maxf(0.0, minf(_points[i].length(), _points[j].length()) - margin - membrane_width * 0.5)


# These primitives are behind the cytoplasm and are only used by the detailed visual.
func _draw() -> void:
	_structure_drawn = detailed_structures
	if not detailed_structures or _points.is_empty():
		return
	if protective_shell_level > 0:
		_draw_shell()
	if cilia_level > 0:
		_draw_cilia()
	if flagella_level > 0:
		_draw_flagellum()


func _draw_shell() -> void:
	var outer := PackedVector2Array()
	var inner := PackedVector2Array()
	var offset := 2.0 + float(protective_shell_level) * 0.85
	for p in _points:
		var direction := p.normalized()
		outer.append(p + direction * offset)
		inner.append(p + direction * offset * 0.48)
	outer.append(outer[0])
	inner.append(inner[0])
	draw_polyline(inner, Color(0.35, 0.59, 0.65, 0.65), 1.4 + float(protective_shell_level) * 0.32, true)
	draw_polyline(outer, Color(0.73, 0.89, 0.88, 0.85), 1.0 + float(protective_shell_level) * 0.18, true)


func _draw_cilia() -> void:
	var count := 12 + cilia_level * 8
	var length := 3.5 + float(cilia_level) * 1.1
	var shell_offset := 0.0 if protective_shell_level == 0 else 2.0 + float(protective_shell_level) * 0.85
	for i in range(count):
		var index := int(float(i) / float(count) * _points.size()) % _points.size()
		var p := _points[index]
		var direction := p.normalized()
		var tangent := direction.orthogonal()
		var wave := sin(elapsed_time * 6.0 - float(i) * 0.43)
		var root := p + direction * shell_offset
		var middle := root + direction * length * 0.53 + tangent * wave * length * 0.22
		var tip := root + direction * length + tangent * (0.27 + wave * 0.38) * length
		draw_polyline(PackedVector2Array([root, middle, tip]), Color(0.76, 0.95, 0.87, 0.77), 0.62, true)


func _draw_flagellum() -> void:
	var index := floori(float(_points.size()) * 0.5)
	var root := _points[index]
	var length := 22.0 + float(flagella_level) * 8.0
	var curve := PackedVector2Array()
	for i in range(33):
		var t := float(i) / 32.0
		var wave := sin(t * TAU * 1.1 - elapsed_time * 5.2) * (2.0 + float(flagella_level)) * t
		curve.append(root + Vector2(-length * t, wave))
	draw_polyline(curve, Color(0.33, 0.59, 0.53, 0.78), 1.7, true)
	draw_polyline(curve, Color(0.78, 0.95, 0.83, 0.92), 0.75, true)
