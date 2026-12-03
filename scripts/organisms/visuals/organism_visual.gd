class_name OrganismVisual
extends RefCounted

const SEGMENTS := 32
var directions := PackedVector2Array()
var outline := PackedVector2Array()
var edge := PackedVector2Array()
var vacuoles := PackedVector2Array()
var mitochondria := PackedVector2Array()


func _init(cell: Organism) -> void:
	outline.resize(SEGMENTS)
	edge.resize(SEGMENTS + 1)
	for n in SEGMENTS:
		directions.append(Vector2.from_angle(TAU * n / SEGMENTS))
	var rng := RandomNumberGenerator.new()
	rng.seed = cell.state.organism_id
	var offset := rng.randf() * TAU
	# Диапазоны количества органелл соответствуют превью редактора.
	var vacuole_count := roundi(lerpf(1.0, 6.0, cell.stats.trait_factor("feeding_efficiency")))
	var mitochondria_count := roundi(lerpf(2.0, 8.0, cell.stats.trait_factor("metabolism")))
	for n in vacuole_count:
		vacuoles.append(Vector2.from_angle(offset + TAU * n / vacuole_count) * rng.randf_range(0.44, 0.65))
	for n in mitochondria_count:
		mitochondria.append(Vector2.from_angle(offset + 0.6 + TAU * n / mitochondria_count) * rng.randf_range(0.58, 0.77))


func draw_at(canvas: Node2D, cell: Organism, selected: bool, at: Vector2,
		size_factor: float = 1.0, shape_weight: float = 1.0) -> void:
	var radius := cell.stats.body_radius
	var phase := cell.state.age * 1.8 + cell.state.organism_id
	var protrusion := cell.phenotype.expressed_level("pseudopodia")
	var pigment := cell.genome.pigmentation
	canvas.draw_set_transform(at, cell.state.direction.angle(), Vector2.ONE * size_factor)
	for n in SEGMENTS:
		var angle := TAU * n / SEGMENTS
		var variation := sin(angle * 3.0 + phase) + sin(angle * 5.0 - phase * 0.7)
		var reach := pow(maxf(directions[n].x, 0.0), 8.0) * (0.23 + 0.15 * sin(phase))
		var point := directions[n] * radius * (1.0 + shape_weight * (variation * 0.06 + reach * minf(protrusion, 1.5)))
		point.x *= lerpf(1.0, cell.genome.body_aspect_ratio, shape_weight)
		outline[n] = point
	draw_membrane(canvas, radius, pigment)
	draw_contents(canvas, radius)
	if selected:
		canvas.draw_arc(Vector2.ZERO, radius * 1.65, 0.0, TAU, 40, Color("#e8ffff"), 1.2, true)
	canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func draw_membrane(canvas: Node2D, radius: float, pigment: Color) -> void:
	for n in SEGMENTS:
		edge[n] = outline[n]
	edge[SEGMENTS] = outline[0]
	canvas.draw_colored_polygon(outline, Color(pigment.lightened(0.2), 0.86))
	canvas.draw_polyline(edge, Color("#386e64"), radius * 0.15, true)
	canvas.draw_polyline(edge, Color("#b4d3a1"), radius * 0.065, true)


func draw_contents(canvas: Node2D, radius: float) -> void:
	var nucleus := Vector2(-0.15, 0.05) * radius
	canvas.draw_circle(nucleus, radius * 0.32, Color("#405f69"), true, -1, true)
	canvas.draw_circle(nucleus, radius * 0.24, Color("#8499a5"), true, -1, true)
	canvas.draw_circle(nucleus - Vector2.ONE * radius * 0.055, radius * 0.11, Color("#526574"), true, -1, true)
	for point in vacuoles:
		canvas.draw_circle(point * radius, radius * 0.14, Color("#d6efcf"), true, -1, true)
		canvas.draw_circle(point * radius, radius * 0.105, Color("#a3c4a0"), true, -1, true)
	for point in mitochondria:
		var along := point.orthogonal() * radius * 0.15
		canvas.draw_line(point * radius - along, point * radius + along, Color("#ad7962"), radius * 0.13, true)


# Обе половины выходят из одного контура. Положение концов анимации следует за живыми клетками.
func draw_division(canvas: Node2D, parent: Organism, child: Organism, other: OrganismVisual,
		progress: float, selected_id: int) -> void:
	var axis := parent.position.direction_to(child.position)
	if axis.is_zero_approx():
		axis = child.state.direction
	var middle := (parent.position + child.position) * 0.5
	var radius := parent.stats.body_radius
	var lobe := radius * 0.72
	var angle := axis.angle()
	if progress < 0.65:
		var pinch := smoothstep(0.0, 0.65, progress)
		var center := parent.position.lerp(middle, pinch)
		canvas.draw_set_transform(center, angle, Vector2.ONE)
		for n in SEGMENTS:
			var dir := directions[n]
			var side := 1.0 if dir.x >= 0.0 else -1.0
			var arc := Vector2.from_angle(2.0 * TAU * n / SEGMENTS)
			var end := side * (Vector2.RIGHT + arc) * lobe
			outline[n] = (dir * radius).lerp(end, pinch)
		draw_membrane(canvas, radius, parent.genome.pigmentation)
		var scale_factor := lerpf(1.0, 0.72, pinch)
		canvas.draw_set_transform(center - axis * lobe * pinch, parent.state.direction.angle(), Vector2.ONE * scale_factor)
		draw_contents(canvas, radius)
		if pinch > 0.001:
			canvas.draw_set_transform(center + axis * lobe * pinch, child.state.direction.angle(), Vector2.ONE * scale_factor * pinch)
			other.draw_contents(canvas, radius)
		canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		if selected_id == parent.state.organism_id or selected_id == child.state.organism_id:
			canvas.draw_arc(center, radius * (1.65 + 0.4 * pinch), 0.0, TAU, 48, Color("#e8ffff"), 1.2, true)
	else:
		var release := smoothstep(0.65, 1.0, progress)
		var scale_factor := lerpf(0.72, 1.0, release)
		draw_at(canvas, parent, selected_id == parent.state.organism_id,
			(middle - axis * lobe).lerp(parent.position, release), scale_factor, release)
		other.draw_at(canvas, child, selected_id == child.state.organism_id,
			(middle + axis * lobe).lerp(child.position, release), scale_factor, release)
