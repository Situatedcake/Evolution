class_name OrganismVisual
extends RefCounted

const Atlas := preload("res://scripts/organisms/visuals/cell_atlas.gd")
const GROUP_TINTS := {1: Color("#79d5dc"), 2: Color("#c0d992"), 3: Color("#dfaf89")}
const BASE_GROUP_TINT := Color("#afcfd1")

var style := PackedInt32Array()
var frames: Array[Texture2D] = [null, null, null, null]
var genome: OrganismGenome
var variant := 0
var next_style_check := -1.0
var tint := Color.WHITE
var tail := PackedVector2Array()
var last_texture: Texture2D
var last_position := Vector2.ZERO
var last_rotation := 0.0
var last_radius := 0.0
var last_stretch := Vector2.ONE


func _init(cell: Organism = null) -> void:
	tail.resize(13)
	if cell != null:
		var family := cell.state.parent_id if cell.state.parent_id > 0 else cell.state.organism_id
		variant = posmod(family, 3)


func prepare(source: OrganismGenome, stats: OrganismStats, species: int) -> void:
	var next_style := PackedInt32Array([
		variant, roundi(stats.trait_factor("membrane_strength") * 7.0),
		source.get_structure_level("pseudopodia"), source.get_structure_level("cilia"),
		source.get_structure_level("protective_shell"), source.get_structure_level("photoreceptor"),
		source.get_structure_level("chloroplasts"), roundi(stats.trait_factor("metabolism") * 2.0),
		roundi(stats.trait_factor("feeding_efficiency") * 3.0), clampi(species, 1, 3),
	])
	if style != next_style:
		style = next_style
		frames = [null, null, null, null]
	genome = source
	var pigment := source.pigmentation
	# The atlas now owns the group palette. Preserve a small individual tint.
	tint = Color.WHITE.lerp(pigment.lightened(0.25), 0.12)


func _frame(lod: int) -> Texture2D:
	if frames[lod] == null:
		frames[lod] = Atlas.texture_for(style, lod)
	return frames[lod]


func draw_at(canvas: CanvasItem, cell: Organism, selected: bool, at: Vector2,
		size_factor: float = 1.0, shape_weight: float = 1.0, lod: int = 2,
		opacity: float = 1.0) -> void:
	if genome != cell.genome or cell.state.age < next_style_check - 1.0 or cell.state.age >= next_style_check:
		prepare(cell.genome, cell.stats, cell.state.species_id)
		next_style_check = cell.state.age + 0.55
	var motion := clampf(cell.state.speed / maxf(cell.stats.max_speed, 0.01), 0.0, 1.0)
	var effort := 0.0
	var gleam := 0.0
	match cell.state.action:
		OrganismState.Action.FEED:
			effort = 0.045
		OrganismState.Action.HUNT:
			effort = 0.068
			gleam = 0.05
		OrganismState.Action.PHOTOSYNTHESIS:
			gleam = 0.16
	effort += clampf(cell.state.division_progress, 0.0, 1.0) * 0.07
	draw_model(canvas, at, cell.stats.body_radius * size_factor, cell.state.direction.angle(),
		cell.state.age * 2.3 + variant, lod, selected, (motion * 0.07 + effort) * shape_weight, gleam, opacity)


func draw_model(canvas: CanvasItem, at: Vector2, radius: float, rotation: float,
		phase: float, lod: int, selected: bool = false, stretch: float = 0.0,
		gleam: float = 0.0, opacity: float = 1.0) -> void:
	var pulse := sin(phase) * (0.023 if lod > 0 else 0.007)
	var proportions := Vector2(genome.body_aspect_ratio * (1.0 + stretch + pulse), 1.0 - stretch * 0.65 - pulse)
	var sprite := _frame(lod)
	var color := tint.lightened(gleam * (0.5 + 0.5 * sin(phase * 0.6)))
	color.a = opacity
	canvas.draw_set_transform(at, rotation, proportions)
	if lod > 0 and genome.get_structure_level("flagella") > 0:
		_draw_flagellum(canvas, radius, phase, lod, color.a)
	var reach := Vector2.ONE * (radius * Atlas.EXTENT)
	canvas.draw_texture_rect(sprite, Rect2(-reach, reach * 2.0), false, color)
	canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if selected:
		draw_selection(canvas, at, radius * maxf(1.46, 1.33 * proportions.x))
	last_texture = sprite
	last_position = at
	last_rotation = rotation
	last_radius = radius
	last_stretch = proportions


func _draw_flagellum(canvas: CanvasItem, radius: float, phase: float, lod: int, opacity: float) -> void:
	var level := genome.get_structure_level("flagella")
	var reach := 0.55 + float(level) * 0.22
	var wave := 0.13 + float(level) * 0.025
	for index in tail.size():
		var t := float(index) / (tail.size() - 1)
		tail[index] = Vector2(-0.77 - reach * t, sin(t * TAU * 1.12 - phase * 2.8) * wave * t) * radius
	canvas.draw_polyline(tail, Color(0.69, 0.87, 0.82, opacity * 0.72), maxf(0.42, radius * 0.062), true)
	if lod == 2:
		canvas.draw_polyline(tail, Color(0.88, 0.97, 0.89, opacity * 0.62), maxf(0.29, radius * 0.022), true)


func draw_selection(canvas: CanvasItem, center: Vector2, radius: float) -> void:
	var zoom_factor := canvas.get_global_transform_with_canvas().get_scale().x
	var stroke := 1.35 / maxf(zoom_factor, 0.1)
	for index in 4:
		var start := index * TAU / 4.0 + 0.10
		var end := start + TAU / 4.0 - 0.20
		canvas.draw_arc(center, radius, start, end, 12, Color("#62dfe52e"), stroke * 3.0, true)
		canvas.draw_arc(center, radius, start, end, 12, Color("#62dfe5ec"), stroke, true)


func draw_division(canvas: CanvasItem, parent: Organism, child: Organism, other: OrganismVisual,
		progress: float, selected_id: int, lod: int = 2, display_scale: float = 1.0) -> void:
	var axis := parent.position.direction_to(child.position)
	if axis.is_zero_approx():
		axis = child.state.direction
	var bud := smoothstep(0.0, 0.64, progress)
	var release := smoothstep(0.52, 1.0, progress)
	var radius := parent.stats.body_radius * display_scale
	var near_center := parent.position + axis * radius * bud * 0.42
	var far_center := parent.position + axis * radius * bud * 0.9
	var left := near_center.lerp(parent.position, release)
	var right := far_center.lerp(child.position, release)
	if lod > 0 and bud > 0.02 and release < 0.9:
		var bridge := parent.genome.pigmentation.lightened(0.28)
		bridge.a = 0.44 * bud * (1.0 - release)
		canvas.draw_line(left, right, bridge, radius * (0.70 - release * 0.44), true)
	draw_at(canvas, parent, selected_id == parent.state.organism_id,
		left, display_scale * lerpf(1.0 - bud * 0.23, 1.0, release), 1.0, lod)
	if bud > 0.01:
		other.draw_at(canvas, child, selected_id == child.state.organism_id,
			right, display_scale * lerpf(0.33 + 0.40 * bud, 1.0, release), 1.0, lod, minf(1.0, bud * 1.7))
