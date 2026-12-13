extends Node2D

const Atlas := preload("res://scripts/organisms/visuals/cell_atlas.gd")
const FONT := preload("res://assets/fonts/Inter-Regular.ttf")
const INK := Color("#d8eef1")

var specimens: Array[Organism] = []
var views: Array[OrganismVisual] = []
var labels: Array[String] = [
	"Demo founder", "Pseudopodia", "Flagella", "Cilia", "Protective shell",
	"Photoreceptor", "Chloroplasts", "Demo predator",
]
var phase := 0.0
var parent_cell: Organism
var child_cell: Organism
var parent_view: OrganismVisual
var child_view: OrganismVisual


func _ready() -> void:
	var founder := OrganismGenome.new()
	for gene: String in TraitCatalog.DATA:
		founder.set_trait_value(gene, 2)
	founder.set_trait_value("mobility", 5)
	founder.set_trait_value("division_rate", 3)
	founder.set_trait_value("feeding_efficiency", 6)
	founder.set_trait_value("sensitivity", 4)
	for structure: String in StructureCatalog.IDS:
		founder.set_structure_level(structure, 0)
	founder.set_structure_level("pseudopodia", 3)
	_add(founder, 1)
	for structure in ["pseudopodia", "flagella", "cilia", "protective_shell", "photoreceptor", "chloroplasts"]:
		var sample := founder.clone()
		sample.set_structure_level("pseudopodia", 0)
		sample.set_structure_level(structure, StructureCatalog.MAX_LEVEL)
		_add(sample, 2 if structure == "chloroplasts" else 1)
	var world := WorldGenerator.generate(52)
	var manager := SimulationManager.new(world, 52)
	manager.seed_demo_ecosystem(0, 1)
	var predator: Organism = manager.organisms.values()[0]
	_add(predator.genome, 3)
	parent_cell = Organism.new(founder, 80, 1)
	parent_cell.position = Vector2(560, 870)
	parent_cell.state.energy = parent_cell.stats.max_energy
	parent_cell.state.division_progress = 1.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 52
	child_cell = parent_cell.divide(81, world, rng, 0)
	assert(child_cell != null and parent_cell.genome != child_cell.genome)
	child_cell.position = Vector2(810, 870)
	parent_view = OrganismVisual.new(parent_cell)
	child_view = OrganismVisual.new(child_cell)
	_verify_style_updates(founder)
	print("V25 ORGANISM VISUAL GALLERY READY")


func _add(genome: OrganismGenome, species: int) -> void:
	var id := specimens.size() + 1
	var cell := Organism.new(genome, id, species)
	cell.state.direction = Vector2.RIGHT
	specimens.append(cell)
	views.append(OrganismVisual.new(cell))


func _verify_style_updates(founder: OrganismGenome) -> void:
	var source := founder.clone()
	var stats := OrganismStats.new(source, OrganismPhenotype.new(source))
	var model := OrganismVisual.new()
	model.prepare(source, stats, 1)
	var prior := model._frame(2)
	for id: String in StructureCatalog.IDS:
		# Flagella have a live curve rather than an atlas image.
		source.set_structure_level(id, 4)
		stats.recalculate()
		model.prepare(source, stats, 1)
		if id != "flagella":
			var updated := model._frame(2)
			assert(updated != prior)
			prior = updated
	var old_radius := stats.body_radius
	source.set_trait_value("size", 10)
	source.set_trait_value("membrane_strength", 10)
	stats.recalculate()
	model.prepare(source, stats, 1)
	assert(stats.body_radius > old_radius and model._frame(2) != prior)
	assert(Atlas.textures.size() <= Atlas.LIMIT)


func _process(delta: float) -> void:
	phase += delta
	queue_redraw()


func _draw() -> void:
	if specimens.is_empty():
		return
	var screen := get_viewport_rect().size
	var scale_fit := minf(screen.x / 1440.0, screen.y / 1000.0)
	draw_rect(Rect2(Vector2.ZERO, screen), Color("#0c2634"))
	draw_string(FONT, Vector2(50, 64) * scale_fit, "EVOLUTION  /  CONTROLLED VISUAL GALLERY",
		HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(29 * scale_fit), INK)
	draw_string(FONT, Vector2(50, 105) * scale_fit, "Isolated structural genes and a real division in a controlled test",
		HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(16 * scale_fit), Color("#9ebfc7"))
	for index in specimens.size():
		var origin := Vector2(190.0 + float(index % 4) * 345.0, 250.0 + floorf(float(index) / 4.0) * 290.0)
		var center := origin * scale_fit
		var cell := specimens[index]
		cell.state.age = phase
		if index == 6:
			cell.state.action = OrganismState.Action.PHOTOSYNTHESIS
		views[index].draw_at(self, cell, false, center, (4.4 if index == 7 else 7.3) * scale_fit, 1.0, 3)
		draw_string(FONT, center + Vector2(-150.0, 119.0) * scale_fit, labels[index],
			HORIZONTAL_ALIGNMENT_CENTER, 300.0 * scale_fit, roundi(18 * scale_fit), INK)
	draw_string(FONT, Vector2(51, 895) * scale_fit, "Division · simulated progression",
		HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(18 * scale_fit), INK)
	parent_cell.position = Vector2(570, 883) * scale_fit
	child_cell.position = Vector2(810, 883) * scale_fit
	var progress := 0.54 + sin(phase * 0.65) * 0.14
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# Scale the shared division artwork to the gallery viewport while keeping real stats unchanged.
	parent_view.draw_division(self, parent_cell, child_cell, child_view, progress, 0, 2, 6.3 * scale_fit)
