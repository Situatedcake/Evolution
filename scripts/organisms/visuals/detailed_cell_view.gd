extends Node2D
# Read-only renderer. Never constructs or advances an Organism.
const CELL := preload("res://scenes/organisms/visualas/amoeba_visual.tscn")
const PALETTE := {
	1: [Color("#94E8E2"), Color("#237177"), Color("#9FE4DF")],
	2: [Color("#C8EAA1"), Color("#527835"), Color("#C6E7A5")],
	3: [Color("#EFB49A"), Color("#96504C"), Color("#F0BD9E")]
}
var body: Node2D
var organs: Node2D
var cell: Organism
var _signature: Array = []
var _last_age := -1.0
var _animated := true
var _timer := 0.0

func bind_cell(source: Organism) -> void:
	var new_cell := cell != source
	if new_cell:
		cell = source
		_signature.clear()
		_last_age = -1.0
	if source == null:
		hide()
		return
	var created := not is_instance_valid(body)
	if created:
		body = CELL.instantiate() as Node2D
		organs = body.get_node("Organelles") as Node2D
		organs.set("visual_seed", source.state.organism_id + 1)
		add_child(body)
		body.set_process(false)
		organs.set_process(false)
		body.set("detailed_membrane", true)
		body.set("detailed_cytoplasm", true)
		body.set("detailed_structures", true)
		for property in ["detailed_nucleus", "detailed_mitochondria", "detailed_vacuoles", "detailed_structures"]:
			organs.set(property, true)
	if new_cell and not created:
		organs.set("visual_seed", source.state.organism_id + 1)
		organs.call("generate_organelles")
	show()
	if new_cell or created:
		refresh(0.0, true)

func refresh(delta: float, force: bool = false) -> void:
	if cell == null or not cell.state.alive or not is_instance_valid(body):
		hide()
		return
	_timer -= delta
	if _timer > 0.0 and not force:
		return
	_timer = 1.0 / 30.0
	var signature: Array = [cell.state.species_id, cell.genome.body_aspect_ratio, cell.genome.pigmentation]
	for key in ["membrane_strength", "plasticity", "mobility", "metabolism", "feeding_efficiency"]:
		signature.append(cell.stats.trait_factor(key))
	for key in StructureCatalog.IDS:
		signature.append(cell.genome.get_structure_level(key))
	var changed := signature != _signature
	if changed:
		_signature = signature
		body.set("membrane_width", lerpf(1.5, 4.5, cell.stats.trait_factor("membrane_strength")))
		body.set("deformation", lerpf(4.0, 18.0, cell.stats.trait_factor("plasticity")))
		body.set("pseudopodia_length", lerpf(10.0, 35.0, cell.stats.trait_factor("plasticity")))
		body.set("pseudopodia_speed", lerpf(0.8, 3.2, cell.stats.trait_factor("mobility")))
		var palette: Array = PALETTE.get(cell.state.species_id, PALETTE[1])
		var center: Color = palette[0]
		var edge: Color = palette[1]
		var rim: Color = palette[2]
		center = center.lerp(cell.genome.pigmentation, 0.10)
		center.a = 0.73
		edge.a = 0.57
		body.set("cytoplasm_color", center)
		body.set("membrane_color", rim)
		body.call("set_visual_genome", cell.genome)
		var material := (body.get_node("Cytoplasm") as Polygon2D).material as ShaderMaterial
		if material != null:
			material.set_shader_parameter("center_color", center)
			material.set_shader_parameter("edge_color", edge)
		var mitochondria := roundi(lerpf(2.0, 8.0, cell.stats.trait_factor("metabolism")))
		var vacuoles := roundi(lerpf(1.0, 6.0, cell.stats.trait_factor("feeding_efficiency")))
		organs.call("set_organelle_counts", mitochondria, vacuoles)
		organs.call("update_organelle_visibility", organs.get("mitochondria"), mitochondria, 10.0)
		organs.call("update_organelle_visibility", organs.get("vacuoles"), vacuoles, 10.0)
	var animated: bool = GameSettings.options.animations
	var age := cell.state.age
	if not force and not changed and animated == _animated and (not animated or is_equal_approx(age, _last_age)):
		return
	_animated = animated
	_last_age = age
	# The biological clock already stops when the simulation is paused.
	# No independent time advances and no random calls enter biology.
	if animated:
		body.set("elapsed_time", age)
		body.set("pseudopodia_time", age * float(body.get("pseudopodia_speed")))
		organs.set("elapsed_time", age)
	body.call("update_shape")
	organs.queue_redraw()

func fit_in(area: Vector2, microscope: bool = false) -> void:
	if cell == null or not is_instance_valid(body):
		return
	var radius: float = body.get("radius")
	var aspect := cell.genome.body_aspect_ratio
	var reach := radius + float(body.get("deformation")) + float(body.get("membrane_width"))
	var pseudo := cell.genome.get_structure_level("pseudopodia")
	if pseudo > 0:
		reach += float(body.get("pseudopodia_length")) * (0.75 + 0.15 * pseudo)
	var shell := cell.genome.get_structure_level("protective_shell")
	var cilia := cell.genome.get_structure_level("cilia")
	if shell > 0:
		reach += 2.0 + 0.85 * shell
	if cilia > 0:
		reach += 3.5 + 1.1 * cilia
	var flagella := cell.genome.get_structure_level("flagella")
	var tail := 22.0 + 8.0 * flagella if flagella > 0 else 0.0
	var factor := minf(area.x / maxf((reach * 2.0 + tail) * aspect, 1.0), area.y / maxf(reach * 2.0, 1.0)) * (0.92 if microscope else 0.94)
	body.scale = Vector2(aspect, 1.0) * maxf(0.001, factor)
	body.position = area * 0.5 + Vector2(tail * aspect * factor * 0.5, 0.0)

func place_world(at: Vector2) -> void:
	if cell == null or not is_instance_valid(body):
		return
	position = at
	rotation = cell.state.direction.angle()
	body.position = Vector2.ZERO
	body.scale = Vector2(cell.genome.body_aspect_ratio, 1.0) * cell.stats.body_radius / maxf(float(body.get("radius")), 1.0)

# Hit testing uses the same local centres and drift as the dynamic renderer.
func feature_at(p: Vector2) -> String:
	if cell == null or not is_instance_valid(body):
		return ""
	var nucleus: Vector2 = Vector2(-4.0, 0.0) + organs.call("get_drift", 0.0)
	var r: float = organs.get("nucleus_radius")
	if p.distance_to(nucleus + Vector2(0.16, 0.10) * r) <= r * 0.31:
		return "Nucleolus"
	if p.distance_to(nucleus) <= r:
		return "Nucleus"
	if cell.genome.get_structure_level("photoreceptor") > 0:
		var photo_r := 2.2 + cell.genome.get_structure_level("photoreceptor") * 0.48
		var photo: Vector2 = organs.call("_safe_center", Vector2(35.0, -12.0) + organs.call("get_drift", 1.8), photo_r + 2.0)
		if p.distance_to(photo) <= photo_r + 1.0:
			return "Photoreceptor"
	for item in organs.get("mitochondria"):
		if float(item.visibility) < 0.5:
			continue
		var center: Vector2 = organs.call("_safe_center", item.position + organs.call("get_drift", item.phase), 8.0)
		var angle := float(item.rotation) + sin(float(organs.get("elapsed_time")) * 0.4 + float(item.phase)) * 0.2
		var offset := (p - center).rotated(-angle)
		if Vector2(offset.x / 7.0, offset.y / 3.6).length() <= 1.0:
			return "Mitochondria"
	var count := cell.genome.get_structure_level("chloroplasts")
	for i in count:
		var angle := TAU * (float(i) + 0.31) / float(count)
		var center: Vector2 = organs.call("_safe_center", Vector2.from_angle(angle) * 36.0 + organs.call("get_drift", angle + 1.2), 8.0)
		if p.distance_to(center) <= 7.0:
			return "Chloroplasts"
	for item in organs.get("vacuoles"):
		if float(item.visibility) < 0.5:
			continue
		var radius := float(item.radius)
		var center: Vector2 = organs.call("_safe_center", item.position + organs.call("get_drift", item.phase), radius + 1.0)
		if p.distance_to(center) <= radius:
			return "Vacuoles"
	var limit: float = body.call("get_inner_limit", p.angle(), 0.0)
	if absf(p.length() - limit) < 4.0:
		return "Membrane"
	if p.length() < limit:
		return "Cytoplasm"
	return ""
